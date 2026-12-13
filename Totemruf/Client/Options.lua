-- Client/Options.lua
-- The settings window (/totemruf), one tab per use case:
--   1 General   design, size & position, display mode, what is shown,
--               interface, size and font of this window
--   2 Ring      ring visibility and behavior, utility spells at the ring
--   3 Bar       bar visibility, totem row, appearance, utility spells in the bar
--   4 Sets      Client/OptionsSets.lua
--   5 Keys      Client/OptionsSets.lua
--   6 Profiles  Client/OptionsProfiles.lua
--
-- Layout grid: sections are full width (FULLW) or two columns (COL1/COL2).
-- Option rows put the mark (check box or choice mark) in one column, the
-- label right of it and the explanation on a common line (DESC_X). Every page
-- lives in a scroll frame; a scroll bar appears when a page is taller than
-- the window. The window itself is insecure; settings that touch secure
-- frames show a notice in combat and are applied after the fight.
local _, ns = ...

local Options = {}
ns.Options = Options

local L = ns.L
local MEDIA = ns.Themes.MEDIA
local FONT = "Fonts\\FRIZQT__.TTF"
local WIDTH, HEIGHT = 700, 660
local PAGE_TOP = -40 -- page coordinates start here (content from y -56)
local TOP_SKIP = 46  -- the scrolling area starts below the tabs (panel y -86)
local SCROLL_GUTTER = 20 -- extra window width on the right for the scroll bar
local RIGHT = 370    -- second column
local MUTED = { 0.72, 0.67, 0.57 }

local panel

-- Helpers ---------------------------------------------------------------------

-- Texts of the window keep their size but take the chosen font: SetFont of
-- every text made here swaps the font file (also later calls by the pages).
local texts = {}
--- Font file chosen for this window (option "font").
local function CurrentFont()
    return ns.Settings.FontFile(ns.db and ns.db.optionsFont)
end

--- Font string in the window style. Its SetFont keeps the size but always
--- uses the chosen font, so the font option reaches every text.
---@param parent table
---@param size number
---@param color? number[]
---@return table fontString
local function Text(parent, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local setFont = fs.SetFont
    fs.SetFont = function(self, _, fontSize, flags)
        self.fontSize, self.fontFlags = fontSize, flags
        return setFont(self, CurrentFont(), fontSize, flags)
    end
    texts[#texts + 1] = fs
    fs:SetFont(FONT, size, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetTextColor(unpack(color or { 0.95, 0.88, 0.70 }))
    return fs
end

--- Bronze plate button with a centered label.
local function PlateButton(parent, width, height, label, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetTexture(MEDIA .. "Plate")
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetTexture(MEDIA .. "Plate")
    b.hl:SetBlendMode("ADD")
    b.hl:SetAlpha(0.35)
    b.text = Text(b, 15)
    b.text:SetPoint("CENTER", 0, 1)
    b.text:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end

-- Plate button that can show a selected (gold) state.
local function ChoiceButton(parent, width, height, label, onClick, fontSize)
    local b = PlateButton(parent, width, height, label, onClick)
    if fontSize then b.text:SetFont(FONT, fontSize, "") end
    b.glow = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.glow:SetTexture(MEDIA .. "PlateSelected")
    b.glow:SetAllPoints()
    b.glow:Hide()
    return b
end

-- Section banner: the diamond cap keeps its size, only the bar is stretched
-- (stretching the whole 256 px texture blurred the diamond on wide pages).
local HEADER_CAP = 40 / 256

-- Small bronze "i": hovering it explains the section (title + text).
local function Info(parent, title, text)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(18, 18)
    b:SetNormalTexture(MEDIA .. "Info")
    b:SetHighlightTexture(MEDIA .. "Info", "ADD")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(title)
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

--- Section header: diamond cap, stretched bar, label and an optional info
--- icon (the cap keeps its size so it never blurs).
local function Section(page, x, y, label, width, info)
    width = width or 276
    local cap = page:CreateTexture(nil, "ARTWORK")
    cap:SetSize(40, 32)
    cap:SetPoint("TOPLEFT", x, y)
    cap:SetTexture(MEDIA .. "Header")
    cap:SetTexCoord(0, HEADER_CAP, 0, 1)
    local bar = page:CreateTexture(nil, "ARTWORK")
    bar:SetSize(width - 40, 32)
    bar:SetPoint("LEFT", cap, "RIGHT", 0, 0)
    bar:SetTexture(MEDIA .. "Header")
    bar:SetTexCoord(HEADER_CAP, 1, 0, 1)
    local t = Text(page, 16)
    t:SetPoint("LEFT", cap, "LEFT", 28, 1)
    t:SetText(label)
    if info then
        local i = Info(page, label, info)
        i:SetPoint("RIGHT", bar, "RIGHT", -8, 2)
    end
end

--- Check box in the window style (24 px by default).
local function CheckBox(parent, size)
    local c = CreateFrame("CheckButton", nil, parent)
    c:SetSize(size or 24, size or 24)
    c:SetNormalTexture(MEDIA .. "CheckBox")
    c:SetCheckedTexture(MEDIA .. "CheckMarkThin")
    return c
end

-- Check box with label and an optional explanation line below it.
local function Option(page, x, y, label, description, onClick)
    local c = CheckBox(page)
    c:SetPoint("TOPLEFT", x, y)
    c:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    local t = Text(page, 16)
    t:SetPoint("LEFT", c, "RIGHT", 10, 0)
    t:SetText(label)
    c.label = t
    if description then
        local d = Text(page, 11, MUTED)
        d:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 36, 0)
        d:SetWidth(WIDTH - 80 - x)
        d:SetJustifyH("LEFT")
        d:SetText(description)
    end
    return c
end

--- Small hint line at the bottom of a page.
local function Hint(page, text)
    local hint = Text(page, 11, MUTED)
    hint:SetPoint("BOTTOM", 0, 14)
    hint:SetWidth(WIDTH - 40)
    hint:SetText(text)
end

--- Red notice line of the window (e.g. "not possible in combat").
local function Notice(msg)
    if panel then panel.notice:SetText(msg or "") end
end

-- Layout grid --------------------------------------------------------------------
-- Two columns of sections (x 14 / 368, 318 wide) or one full-width section
-- (672 wide); content starts 16 px inside a section, 44 px below its top.
local COL1, COL2, COLW, FULLW = 14, 368, 318, WIDTH - 28
local C1, C2 = COL1 + 16, COL2 + 16

-- One option per row: check box + label on the left, the explanation to the
-- right of it on a common line (DESC_X), vertically centered on the row.
local DESC_X = C1 + 282
local ROW = 30 -- row step of option lists
--- One option per row: check box and label on the left, the explanation
--- on the common line (DESC_X).
---@return table checkButton
local function RowOption(page, y, label, description, onClick)
    local c = Option(page, C1 + 4, y - 3, label, nil, onClick)
    c.label:SetFont(FONT, 15, "")
    c.label:SetWidth(DESC_X - C1 - 44)
    c.label:SetJustifyH("LEFT")
    c.label:SetWordWrap(false)
    if description then
        local d = Text(page, 11, MUTED)
        d:SetPoint("LEFT", page, "TOPLEFT", DESC_X, y - 14)
        d:SetWidth(WIDTH - 14 - 16 - DESC_X)
        d:SetJustifyH("LEFT")
        d:SetText(description)
    end
    return c
end

-- Several exclusive choices, one per row (like the check box rows): round
-- mark + name on the left, the explanation on the common line (DESC_X).
-- Returns the buttons (Select / SetEnabled) and the y below the group.
local SECTION_GAP, BLOCK_GAP = 38, 16 -- section header -> first row, group -> next block
--- Several exclusive choices, one per row (like RowOption): choice mark and
--- name on the left, the explanation on the common line.
---@param specs { [1]: string, [2]: string, [3]: string|nil }[] value, name, explanation
---@param onPick fun(value: string)
---@return table buttons with Select(value) and SetEnabled(on)
---@return number y below the group
local function RadioGroup(page, y, title, specs, onPick)
    if title then
        local t = Text(page, 15)
        t:SetPoint("TOPLEFT", C1, y - 4)
        t:SetText(title)
        y = y - 26
    end
    local buttons = {}
    for i, spec in ipairs(specs) do
        local c = CreateFrame("CheckButton", nil, page)
        c:SetSize(24, 24)
        c:SetPoint("TOPLEFT", C1 + 4, y - 2)
        c:SetNormalTexture(MEDIA .. "Radio")
        c:SetCheckedTexture(MEDIA .. "RadioDot")
        c.value = spec[1]
        local label = Text(page, 15)
        label:SetPoint("LEFT", c, "RIGHT", 10, 0)
        label:SetWidth(DESC_X - C1 - 44)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        label:SetText(spec[2])
        c.label = label
        if spec[3] then
            local d = Text(page, 11, MUTED)
            d:SetPoint("LEFT", page, "TOPLEFT", DESC_X, y - 14)
            d:SetWidth(WIDTH - 14 - 16 - DESC_X)
            d:SetJustifyH("LEFT")
            d:SetText(spec[3])
            c.desc = d
        end
        c:SetScript("OnClick", function(self)
            if InCombatLockdown() then
                Notice(L.OPTIONS_COMBAT)
                buttons.Select(buttons.value)
                return
            end
            onPick(self.value)
        end)
        buttons[i] = c
        y = y - ROW
    end
    function buttons.Select(value)
        buttons.value = value
        for _, c in ipairs(buttons) do c:SetChecked(c.value == value) end
    end
    function buttons.SetEnabled(on)
        for _, c in ipairs(buttons) do
            c:SetEnabled(on)
            c:SetAlpha(on and 1 or 0.4)
            c.label:SetAlpha(on and 1 or 0.4)
            if c.desc then c.desc:SetAlpha(on and 1 or 0.4) end
        end
    end
    return buttons, y - BLOCK_GAP
end

-- Bar across the page: which design these settings belong to, and whether it is active.
local function DesignBanner(page, themeKey, text)
    local b = CreateFrame("Frame", nil, page)
    b:SetPoint("TOPLEFT", COL1, -56)
    b:SetSize(FULLW, 26)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.24, 0.19, 0.11, 0.75)
    local t = Text(b, 12, { 0.92, 0.84, 0.66 })
    t:SetPoint("LEFT", 12, 0)
    t:SetText(text)
    b.state = Text(b, 11, MUTED)
    b.state:SetPoint("RIGHT", -12, 0)
    function b.Refresh()
        local active = ns.db.theme == themeKey
        b.state:SetText(active and L.BANNER_ACTIVE or L.BANNER_INACTIVE)
        if active then b.state:SetTextColor(0.55, 0.86, 0.47) else b.state:SetTextColor(unpack(MUTED)) end
    end
    return b
end

-- General --------------------------------------------------------------------------

--- Marks the card of the active design.
local function RefreshCards()
    for _, card in ipairs(panel.cards) do
        local selected = card.themeKey == ns.db.theme
        card.bg:SetTexture(MEDIA .. (selected and "CardSelected" or "Card"))
        card.check:SetShown(selected)
    end
end

--- Value text and fill of the scale slider.
local function RefreshScale()
    local value = math.floor(ns.db.scale * 100 + 0.5)
    panel.scaleValue:SetText(value .. " %")
    local min, max = panel.slider:GetMinMaxValues()
    local width = panel.slider:GetWidth() - 8
    panel.sliderFill:SetWidth(math.max(1, width * (value - min) / (max - min)))
end

--- Starts or ends the position edit mode (out of combat).
local function SetEdit(on)
    if on and InCombatLockdown() then
        panel.edit:SetChecked(false)
        Notice(L.OPTIONS_COMBAT)
        return
    end
    if on then
        if not ns.Ring.SetEditMode(true) then
            panel.edit:SetChecked(false)
            return
        end
    elseif ns.Ring.IsEditing() then
        ns.Ring.SetEditMode(false) -- discards an unlocked move
    end
    panel.edit:SetChecked(on)
    panel.fix:SetEnabled(on)
    panel.fix:SetAlpha(on and 1 or 0.5)
    Notice("")
end

--- Saves the dragged position and ends the edit mode.
local function LockPosition()
    if not ns.Ring.IsEditing() then return end
    if InCombatLockdown() then
        Notice(L.OPTIONS_COMBAT)
        return
    end
    local x, y = ns.Ring.DisplayOffset()
    ns.db.position.x = math.floor(x + 0.5)
    ns.db.position.y = math.floor(y + 0.5)
    SetEdit(false)
end

--- Scale slider: applies the new scale (keeps an unlocked edit position).
local function OnScaleChanged(_, value)
    value = math.floor(value / 5 + 0.5) * 5
    local scale = ns.Settings.ClampScale(value / 100)
    if scale == ns.db.scale then return end
    ns.db.scale = scale
    RefreshScale()
    if ns.Ring.IsEditing() then
        -- keep the (not yet locked) preview center while scaling
        local x, y = ns.Ring.DisplayOffset()
        if not ns.Ring.ApplyPosition(ns.db) then Notice(L.OPTIONS_COMBAT) end
        ns.Ring.PlaceDisplay(scale, x, y)
    elseif not ns.Ring.ApplyPosition(ns.db) then
        Notice(L.OPTIONS_COMBAT)
    end
end

-- Labelled slider with its value to the right; get/set in slider units.
local function ValueSlider(page, x, y, label, min, max, step, format, get, set, width)
    local t = Text(page, 15)
    t:SetPoint("TOPLEFT", x, y)
    t:SetText(label)
    local slider = CreateFrame("Slider", nil, page)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(width or 200, 18)
    slider:SetPoint("TOPLEFT", x, y - 26)
    slider:SetMinMaxValues(min, max)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetTexture(MEDIA .. "SliderTrack")
    slider:SetThumbTexture(MEDIA .. "SliderThumb")
    slider:GetThumbTexture():SetSize(24, 24)
    local value = Text(page, 14)
    value:SetPoint("LEFT", slider, "RIGHT", 14, 0)
    function slider.Refresh()
        local v = get()
        value:SetText(format:format(v))
        if math.floor((slider:GetValue() or -1) + 0.5) ~= v then slider:SetValue(v) end
    end
    slider:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        if v == get() then return end
        set(v)
        slider.Refresh()
    end)
    return slider
end

--- Design card (preview picture, name, check mark); a click picks the design.
local function CreateCard(page, index, theme)
    local card = CreateFrame("Button", nil, page)
    card:SetSize(124, 150)
    card:SetPoint("TOPLEFT", page, "TOPLEFT", C1 - 6 + (index - 1) * 140, -96)
    card.themeKey = theme.key
    card.bg = card:CreateTexture(nil, "BACKGROUND")
    card.bg:SetAllPoints()
    card.preview = card:CreateTexture(nil, "ARTWORK")
    card.preview:SetSize(104, 104)
    card.preview:SetPoint("TOP", 0, -8)
    card.preview:SetTexture(theme.preview)
    card.label = PlateButton(card, 118, 32, L[theme.labelKey])
    card.label:SetPoint("BOTTOM", 0, 4)
    card.label:EnableMouse(false)
    card.check = card:CreateTexture(nil, "OVERLAY")
    card.check:SetSize(22, 22)
    card.check:SetPoint("TOPRIGHT", -4, -4)
    card.check:SetTexture(MEDIA .. "CheckMarkThin")
    card:SetScript("OnClick", function()
        if ns.Ring.IsEditing() then SetEdit(false) end
        ns.db.theme = theme.key
        RefreshCards()
        if not ns.ApplyTheme() then Notice(L.OPTIONS_COMBAT) end
        panel.ringBanner.Refresh()
        panel.barBanner.Refresh()
    end)
    return card
end

--- Selects the active display mode (classic / sets).
function Options.RefreshMode()
    if not panel then return end
    panel.modeButtons.Select(ns.charDB.displayMode)
    panel.styleButtons.Select(ns.db.style)
    panel.plainDark:SetChecked(ns.db.plainDark and true or false)
    panel.plainDark:SetEnabled(ns.db.style == "dark")
    panel.plainDark:SetAlpha(ns.db.style == "dark" and 1 or 0.4)
end

--- Tab "General".
local function CreateGeneralPage(page)
    -- Design (left)
    Section(page, COL1, -56, L.OPTIONS_DESIGN, COLW, L.INFO_DESIGN)
    panel.cards = {}
    for i, theme in ipairs(ns.Themes.List()) do
        if i <= 2 then panel.cards[i] = CreateCard(page, i, theme) end
    end

    -- Size & position (right)
    Section(page, COL2, -56, L.OPTIONS_POSITION, COLW, L.INFO_POSITION)
    local scaleLabel = Text(page, 15)
    scaleLabel:SetPoint("TOPLEFT", C2, -100)
    scaleLabel:SetText(L.OPTIONS_SCALE)
    panel.scaleValue = Text(page, 14)
    local slider = CreateFrame("Slider", nil, page)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(220, 18)
    slider:SetPoint("TOPLEFT", C2, -126)
    slider:SetMinMaxValues(ns.Settings.MIN_SCALE * 100, ns.Settings.MAX_SCALE * 100)
    slider:SetValueStep(5)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetTexture(MEDIA .. "SliderTrack")
    panel.sliderFill = slider:CreateTexture(nil, "ARTWORK")
    panel.sliderFill:SetHeight(18)
    panel.sliderFill:SetPoint("LEFT", 4, 0)
    panel.sliderFill:SetTexture(MEDIA .. "SliderFill")
    slider:SetThumbTexture(MEDIA .. "SliderThumb")
    slider:GetThumbTexture():SetSize(26, 26)
    slider:SetValue(ns.db.scale * 100)
    slider:SetScript("OnValueChanged", OnScaleChanged)
    panel.slider = slider
    panel.scaleValue:SetPoint("LEFT", slider, "RIGHT", 14, 0)
    panel.edit = Option(page, C2 - 2, -160, L.OPTIONS_EDIT, nil, function(on) SetEdit(on) end)
    panel.fix = PlateButton(page, 220, 36, L.OPTIONS_FIX, LockPosition)
    panel.fix:SetPoint("TOPLEFT", C2, -198)

    -- Display: classic / sets
    local y = -250
    Section(page, COL1, y, L.SECTION_DISPLAY, FULLW, L.INFO_MODE)
    panel.modeButtons, y = RadioGroup(page, y - SECTION_GAP, nil, {
        { "classic", L.SETS_CLASSIC, L.MODE_CLASSIC_DESC },
        { "sets", L.SETS_SETS, L.MODE_SETS_DESC },
    }, function(value)
        ns.charDB.displayMode = value
        ns.ApplyTheme()
        Options.RefreshMode()
    end)
    -- Style of ring and bar: only looks, so it also switches in combat
    panel.styleButtons, y = RadioGroup(page, y, L.OPTIONS_STYLE, {
        { "bronze", L.STYLE_BRONZE, L.STYLE_BRONZE_DESC },
        { "dark", L.STYLE_DARK, L.STYLE_DARK_DESC },
    }, function(value)
        ns.db.style = value
        ns.Ring.Refresh()
        ns.Bar.ApplyStyle()
        Options.RefreshMode()
    end)
    panel.plainDark = RowOption(page, y + BLOCK_GAP, L.OPTIONS_PLAIN_DARK, L.OPTIONS_PLAIN_DARK_DESC, function(on)
        ns.db.plainDark = on
        ns.Ring.Refresh()
        ns.Bar.ApplyStyle()
    end)
    y = y - ROW

    -- Show: what appears on ring and bar
    Section(page, COL1, y, L.SECTION_SHOW, FULLW, L.INFO_SHOW)
    y = y - SECTION_GAP
    panel.timers = RowOption(page, y, L.OPTIONS_TIMERS, L.OPTIONS_TIMERS_DESC, function(on)
        ns.db.showTimers = on
        ns.Ring.UpdateTimers()
        ns.Bar.UpdateTimers()
    end)
    panel.ranks = RowOption(page, y - ROW, L.OPTIONS_RANKS, L.OPTIONS_RANKS_DESC, function(on)
        ns.db.showRanks = on
        ns.RebuildTotems()
        if InCombatLockdown() then Notice(L.OPTIONS_COMBAT) end
    end)
    panel.tooltips = RowOption(page, y - 2 * ROW, L.OPTIONS_TOOLTIPS, L.OPTIONS_TOOLTIPS_DESC, function(on)
        ns.db.showTooltips = on
    end)
    panel.effect = RowOption(page, y - 3 * ROW, L.OPTIONS_EFFECT, L.OPTIONS_EFFECT_DESC, function(on)
        ns.db.callEffect = on
        if on then ns.Effects.Play() end
    end)
    y = y - 4 * ROW - BLOCK_GAP

    -- Interface
    Section(page, COL1, y, L.OPTIONS_INTERFACE, FULLW, L.INFO_INTERFACE)
    y = y - SECTION_GAP
    panel.minimap = RowOption(page, y, L.OPTIONS_MINIMAP, nil, function(on)
        ns.db.minimap.show = on
        ns.MinimapButton.Apply()
    end)
    panel.hideBar = RowOption(page, y - ROW, L.OPTIONS_HIDE_TOTEMBAR, L.OPTIONS_HIDE_TOTEMBAR_DESC, function(on)
        ns.db.hideBlizzardTotemBar = on
        if not ns.ApplyBlizzardTotemBar() then Notice(L.OPTIONS_COMBAT) end
    end)
    y = y - 2 * ROW - BLOCK_GAP

    -- This window: size and font (per computer)
    Section(page, COL1, y, L.SECTION_WINDOW, FULLW, L.INFO_WINDOW)
    y = y - SECTION_GAP
    panel.windowScale = ValueSlider(page, C1, y, L.OPTIONS_WINDOW_SIZE, 70, 130, 5, "%d %%",
        function() return math.floor(ns.Settings.ClampOptionsScale(ns.db.optionsScale) * 100 + 0.5) end,
        function(v)
            -- applied when the mouse is released: scaling while dragging moves
            -- the slider under the mouse and makes the value jump
            ns.db.optionsScale = ns.Settings.ClampOptionsScale(v / 100)
        end)
    panel.windowScale:SetScript("OnMouseUp", function()
        panel:SetScale(ns.Settings.ClampOptionsScale(ns.db.optionsScale))
    end)
    local fonts = {}
    for _, f in ipairs(ns.Settings.FONTS) do fonts[#fonts + 1] = { f.key, f.label, L["FONT_DESC_" .. f.key] } end
    panel.fontButtons, y = RadioGroup(page, y - 62, L.OPTIONS_WINDOW_FONT, fonts, function(value)
        ns.db.optionsFont = value
        Options.ApplyFont()
        panel.fontButtons.Select(value)
    end)
    page:SetHeight(-y + 10)
end

-- Utility spells (ring page: show + angle, bar page: show) -----------------------

--- Shows the element ring as preview while utility spells are configured.
local function ShowUtilityPreview()
    if ns.Ring.GetMode() ~= "ring" or ns.Ring.IsEditing() or ns.Ring.IsPreview() then return end
    if ns.Ring.SetPreview("element") then panel.utilityPreview = true end
end

-- Utility spell rows share the option grid: check mark in the mark column,
-- icon + name in the name column, slider (ring) on the description line.
local UTIL_ROW = 34
local NAME_X = C1 + 4 + 24 + 10 -- where option and choice labels start

--- Round spell icon in a bronze ring.
local function UtilityIcon(page)
    local icon = page:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    ns.RoundIcon(icon)
    local ring = page:CreateTexture(nil, "OVERLAY")
    ring:SetSize(30, 30)
    ring:SetPoint("CENTER", icon, "CENTER")
    ring:SetTexture(MEDIA .. "IconRing")
    return icon, ring
end

--- Check mark, icon and name of a utility spell row.
local function UtilityBase(page, y)
    local row = {}
    row.check = CheckBox(page)
    row.check:SetPoint("TOPLEFT", C1 + 4, y - 5)
    row.icon, row.ring = UtilityIcon(page)
    row.icon:SetPoint("CENTER", page, "TOPLEFT", NAME_X + 13, y - 17)
    row.name = Text(page, 15)
    row.name:SetPoint("LEFT", page, "TOPLEFT", NAME_X + 36, y - 17)
    row.name:SetWidth(DESC_X - NAME_X - 46)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    return row
end

--- Utility row `i` of the ring page (show + position slider).
local function RingUtilityRow(i)
    local row = panel.ringUtilityRows[i]
    if row then return row end
    local page = panel.pages[2]
    local y = panel.ringUtilityTop - (i - 1) * UTIL_ROW
    row = UtilityBase(page, y)
    row.slider = CreateFrame("Slider", nil, page)
    row.slider:SetOrientation("HORIZONTAL")
    row.slider:SetSize(220, 16)
    row.slider:SetPoint("LEFT", page, "TOPLEFT", DESC_X, y - 17)
    row.slider:SetMinMaxValues(0, 345)
    row.slider:SetValueStep(15)
    if row.slider.SetObeyStepOnDrag then row.slider:SetObeyStepOnDrag(true) end
    local track = row.slider:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetTexture(MEDIA .. "SliderTrack")
    row.slider:SetThumbTexture(MEDIA .. "SliderThumb")
    row.slider:GetThumbTexture():SetSize(22, 22)
    row.value = Text(page, 14)
    row.value:SetPoint("LEFT", row.slider, "RIGHT", 14, 0)
    row.parts = { row.icon, row.ring, row.name, row.check, row.slider, row.value }
    panel.ringUtilityRows[i] = row
    return row
end

--- Utility row `i` of the bar page (show).
local function BarUtilityRow(i)
    local row = panel.barUtilityRows[i]
    if row then return row end
    local page = panel.pages[3]
    row = UtilityBase(page, panel.barUtilityTop - (i - 1) * UTIL_ROW)
    row.parts = { row.icon, row.ring, row.name, row.check }
    panel.barUtilityRows[i] = row
    return row
end

--- Fills the utility rows of the ring and bar pages from the settings.
function Options.RefreshUtility()
    if not panel then return end
    local list = ns.utility or {}
    for i = 1, 3 do
        local u = list[i]
        local ringRow, barRow = RingUtilityRow(i), BarUtilityRow(i)
        if u then
            local cfg = ns.db.utility[u.key]
            for _, row in ipairs({ ringRow, barRow }) do
                row.icon:SetTexture(u.icon)
                row.icon:SetDesaturated(u.status ~= "ready")
                row.name:SetText(u.name)
                for _, part in ipairs(row.parts) do part:Show() end
            end
            ringRow.check:SetChecked(cfg.show)
            ringRow.check:SetScript("OnClick", function(self)
                cfg.show = self:GetChecked() and true or false
                ns.RebuildTotems()
                ShowUtilityPreview()
            end)
            ringRow.slider:SetScript("OnValueChanged", nil)
            ringRow.slider:SetValue(cfg.angle)
            ringRow.value:SetText(cfg.angle .. "°")
            ringRow.slider:SetScript("OnValueChanged", function(_, value)
                local angle = ns.Settings.ClampAngle(math.floor(value / 15 + 0.5) * 15)
                if angle == cfg.angle then return end
                cfg.angle = angle
                ringRow.value:SetText(angle .. "°")
                ns.RebuildTotems()
                ShowUtilityPreview()
                if InCombatLockdown() then Notice(L.OPTIONS_COMBAT) end
            end)
            barRow.check:SetChecked(cfg.bar ~= false)
            barRow.check:SetScript("OnClick", function(self)
                cfg.bar = self:GetChecked() and true or false
                ns.RebuildTotems()
                if InCombatLockdown() then Notice(L.OPTIONS_COMBAT) end
            end)
        else
            for _, row in ipairs({ ringRow, barRow }) do
                for _, part in ipairs(row.parts) do part:Hide() end
            end
        end
    end
end

-- Ring ------------------------------------------------------------------------------

-- Key of "open ring / bar", shown where it matters.
local function KeyHint(fs)
    local key = GetBindingKey("CLICK TotemrufSelectButton:LeftButton")
    if key then
        fs:SetText(L.KEY_HINT:format(GetBindingText and GetBindingText(key) or key))
        fs:SetTextColor(1, 0.85, 0.4)
    else
        fs:SetText(L.KEY_HINT_NONE)
        fs:SetTextColor(1, 0.5, 0.4)
    end
end

--- Selects the visibility choices of ring and bar and shows the key hint.
function Options.RefreshRingShow()
    if not panel then return end
    local value = not ns.db.alwaysShow and "key" or (ns.db.ringHover and "hover" or "always")
    panel.ringShowButtons.Select(value)
    panel.barShowButtons.Select(not ns.db.barAlwaysShow and "key" or (ns.db.barHover and "hover" or "always"))
    KeyHint(panel.ringKey)
    KeyHint(panel.barKey)
end

--- Selects the ring's "after placing" choice.
function Options.RefreshAfterCast()
    if not panel then return end
    panel.afterCastButtons.Select(ns.db.afterCast)
end

--- Tab "Ring".
local function CreateRingPage(page)
    panel.ringBanner = DesignBanner(page, "runes", L.BANNER_RING)

    local y = -92
    Section(page, COL1, y, L.SECTION_BEHAVIOR, FULLW, L.INFO_RING_BEHAVIOR)
    panel.ringShowButtons, y = RadioGroup(page, y - SECTION_GAP, L.RING_SHOW, {
        { "key", L.RING_SHOW_KEY, L.RING_SHOW_KEY_DESC },
        { "hover", L.RING_SHOW_HOVER, L.RING_SHOW_HOVER_DESC },
        { "always", L.RING_SHOW_ALWAYS, L.RING_SHOW_ALWAYS_DESC },
    }, function(value)
        if ns.Ring.IsEditing() then SetEdit(false) end
        ns.db.alwaysShow = value ~= "key"
        ns.db.ringHover = value == "hover"
        ns.ApplyTheme()
        Options.RefreshRingShow()
    end)
    panel.ringKey = Text(page, 12, { 1, 0.85, 0.4 })
    panel.ringKey:SetPoint("TOPLEFT", C1 + 38, y + 4)
    y = y - 26
    panel.afterCastButtons, y = RadioGroup(page, y, L.OPTIONS_AFTER_CAST, {
        { "return", L.OPTIONS_AFTER_RETURN, L.AFTER_RETURN_DESC },
        { "stay", L.OPTIONS_AFTER_STAY, L.AFTER_STAY_DESC },
    }, function(value)
        ns.db.afterCast = value
        ns.ApplyTheme()
        Options.RefreshAfterCast()
    end)

    y = y - BLOCK_GAP + 10
    Section(page, COL1, y, L.RING_UTILITY, FULLW, L.INFO_UTILITY)
    local head = Text(page, 12, MUTED)
    head:SetPoint("LEFT", page, "TOPLEFT", DESC_X, y - SECTION_GAP - 2)
    head:SetText(L.UTILITY_ANGLE)
    panel.ringUtilityTop = y - SECTION_GAP - 14
    Hint(page, L.UTILITY_HINT_RING)
    page:SetHeight(math.max(page:GetHeight(), -(panel.ringUtilityTop - 3 * 34) + 34))
end

-- Bar --------------------------------------------------------------------------------

--- Selects orientation and row side (row side only for a vertical bar).
function Options.RefreshBarLayout()
    if not panel then return end
    panel.layoutButtons.Select(ns.db.barLayout)
    panel.orientationButtons.Select(ns.db.barOrientation)
    panel.rowSideButtons.Select(ns.db.barRowSide)
    -- the one-row bar has no rows beside it
    panel.rowSideButtons.SetEnabled(ns.db.barOrientation == "vertical" and ns.db.barLayout ~= "pages")
end

--- Selects the bar's "after placing" (totem row) choice.
function Options.RefreshBarVisibility()
    if not panel then return end
    panel.barVisibilityButtons.Select(ns.db.rowVisibility)
end

--- Tab "Bar".
local function CreateBarPage(page)
    panel.barBanner = DesignBanner(page, "bar", L.BANNER_BAR)

    -- Behavior
    local y = -92
    Section(page, COL1, y, L.SECTION_BEHAVIOR, FULLW, L.INFO_BAR_BEHAVIOR)
    panel.barShowButtons, y = RadioGroup(page, y - SECTION_GAP, L.RING_SHOW, {
        { "key", L.RING_SHOW_KEY, L.BAR_SHOW_KEY_DESC },
        { "hover", L.RING_SHOW_HOVER, L.BAR_SHOW_HOVER_DESC },
        { "always", L.RING_SHOW_ALWAYS, L.BAR_SHOW_ALWAYS_DESC },
    }, function(value)
        if ns.Ring.IsEditing() then SetEdit(false) end
        ns.db.barAlwaysShow = value ~= "key"
        ns.db.barHover = value == "hover"
        ns.ApplyTheme()
        Options.RefreshRingShow()
    end)
    panel.barKey = Text(page, 12, { 1, 0.85, 0.4 })
    panel.barKey:SetPoint("TOPLEFT", C1 + 38, y + 4)
    y = y - 26
    panel.barVisibilityButtons, y = RadioGroup(page, y, L.OPTIONS_ROW_VISIBILITY, {
        { "close", L.OPTIONS_ROW_CLOSE, L.ROW_CLOSE_DESC },
        { "fade", L.OPTIONS_ROW_FADE, L.ROW_FADE_DESC },
        { "keep", L.OPTIONS_ROW_KEEP, L.ROW_KEEP_DESC },
    }, function(value)
        if ns.Ring.IsEditing() then SetEdit(false) end
        ns.db.rowVisibility = value
        ns.ApplyTheme()
        Options.RefreshBarVisibility()
    end)

    -- Appearance
    y = y - BLOCK_GAP + 10
    Section(page, COL1, y, L.BAR_LOOK, FULLW, L.INFO_BAR)
    y = y - SECTION_GAP
    panel.barScale = ValueSlider(page, C1, y, L.OPTIONS_BAR_SIZE, 50, 150, 5, "%d %%",
        function() return math.floor(ns.Settings.ClampBarScale(ns.db.barScale) * 100 + 0.5) end,
        function(v)
            ns.db.barScale = ns.Settings.ClampBarScale(v / 100)
            if not ns.Ring.ApplyPosition(ns.db) then Notice(L.OPTIONS_COMBAT) end
        end)
    panel.barGap = ValueSlider(page, C2, y, L.OPTIONS_BAR_GAP, ns.Settings.MIN_GAP, ns.Settings.MAX_GAP, 1, "%d px",
        function() return ns.Settings.ClampGap(ns.db.barGap) end,
        function(v)
            ns.db.barGap = ns.Settings.ClampGap(v)
            ns.RebuildTotems()
            if InCombatLockdown() then Notice(L.OPTIONS_COMBAT) end
        end)
    local function Relayout()
        ns.RebuildTotems()
        ns.Ring.ApplyPosition(ns.db)
        Options.RefreshBarLayout()
    end
    panel.layoutButtons, y = RadioGroup(page, y - 62, L.OPTIONS_BAR_LAYOUT, {
        { "rows", L.OPTIONS_BAR_LAYOUT_ROWS, L.BAR_LAYOUT_ROWS_DESC },
        { "pages", L.OPTIONS_BAR_LAYOUT_PAGES, L.BAR_LAYOUT_PAGES_DESC },
    }, function(value)
        if InCombatLockdown() then
            Options.RefreshBarLayout()
            Notice(L.OPTIONS_COMBAT)
            return
        end
        ns.db.barLayout = value
        ns.ApplyTheme()
        Relayout()
    end)
    panel.orientationButtons, y = RadioGroup(page, y, L.OPTIONS_BAR_ORIENTATION, {
        { "horizontal", L.OPTIONS_BAR_HORIZONTAL, L.BAR_HORIZONTAL_DESC },
        { "vertical", L.OPTIONS_BAR_VERTICAL, L.BAR_VERTICAL_DESC },
    }, function(value)
        ns.db.barOrientation = value
        Relayout()
    end)
    panel.rowSideButtons, y = RadioGroup(page, y, L.OPTIONS_BAR_ROWS, {
        { "right", L.OPTIONS_BAR_RIGHT, L.BAR_RIGHT_DESC },
        { "left", L.OPTIONS_BAR_LEFT, L.BAR_LEFT_DESC },
    }, function(value)
        ns.db.barRowSide = value
        Relayout()
    end)
    panel.barSetNames = RowOption(page, y, L.OPTIONS_BAR_SET_NAMES, L.OPTIONS_BAR_SET_NAMES_DESC, function(on)
        ns.db.barSetNames = on
        ns.RebuildTotems() -- bar height changes with the names
        if InCombatLockdown() then Notice(L.OPTIONS_COMBAT) end
    end)
    panel.barLogo = RowOption(page, y - ROW, L.OPTIONS_BAR_LOGO, L.OPTIONS_BAR_LOGO_DESC, function(on)
        if InCombatLockdown() then
            panel.barLogo:SetChecked(ns.db.barLogo ~= false)
            Notice(L.OPTIONS_COMBAT)
            return
        end
        ns.db.barLogo = on
        ns.RebuildTotems()
        ns.Ring.ApplyPosition(ns.db)
    end)
    y = y - 2 * ROW - BLOCK_GAP

    -- Utility spells in the bar
    Section(page, COL1, y, L.BAR_UTILITY, FULLW, L.INFO_BAR_UTILITY)
    panel.barUtilityTop = y - SECTION_GAP + 4
    page:SetHeight(-(panel.barUtilityTop - 3 * 34) + 16)
end

-- Window -------------------------------------------------------------------------

--- Creates the window, the tabs and every page (on first open).
local function Create()
    panel = CreateFrame("Frame", "TotemrufOptions", UIParent)
    panel:SetSize(WIDTH + SCROLL_GUTTER, HEIGHT)
    panel:SetPoint("LEFT", UIParent, "LEFT", 80, 0)
    panel:SetFrameStrata("HIGH")
    panel:EnableMouse(true)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    panel:Hide()
    tinsert(UISpecialFrames, "TotemrufOptions") -- Escape closes the window

    panel.bg = panel:CreateTexture(nil, "BACKGROUND")
    panel.bg:SetAllPoints()
    panel.bg:SetTexture(MEDIA .. "Panel")
    -- dark backing: the panel texture is slightly translucent, bright chat
    -- text behind the window must not shine through
    local backing = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
    backing:SetPoint("TOPLEFT", 10, -10)
    backing:SetPoint("BOTTOMRIGHT", -10, 10)
    backing:SetColorTexture(0.03, 0.025, 0.02, 0.85)

    -- Title plate with the Totemruf crest above it
    local title = panel:CreateTexture(nil, "ARTWORK")
    title:SetSize(230, 58)
    title:SetPoint("TOP", panel, "TOPLEFT", WIDTH / 2, 14) -- centered over the content
    title:SetTexture(MEDIA .. "Plate")
    local crest = panel:CreateTexture(nil, "BORDER")
    crest:SetSize(104, 104)
    crest:SetPoint("BOTTOM", title, "TOP", 0, -26)
    crest:SetTexture(MEDIA .. "Logo-Crest")
    local titleText = Text(panel, 24, { 1.0, 0.86, 0.55 })
    titleText:SetPoint("CENTER", title, "CENTER", 0, 1)
    titleText:SetText("Totemruf")

    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 2, 2)

    -- Tabs: one per use case
    panel.tabs = {}
    local tabLabels = { L.TAB_GENERAL, L.TAB_RING, L.TAB_BAR, L.TAB_SETS, L.TAB_KEYS, L.TAB_PROFILES }
    for i, label in ipairs(tabLabels) do
        local tab = ChoiceButton(panel, 104, 32, label, function() Options.ShowPage(i) end, 12)
        tab:SetPoint("TOPLEFT", (WIDTH - #tabLabels * 108) / 2 + 2 + (i - 1) * 108, -50)
        panel.tabs[i] = tab
    end

    -- Pages: each lives in a scroll frame; a slim scroll bar appears as soon
    -- as a page is taller than the window (page:SetHeight).
    panel.pages = {}
    for i = 1, #tabLabels do
        -- the visible area starts below the tabs; the page keeps its
        -- coordinates (top at PAGE_TOP) and starts scrolled by TOP_SKIP
        local scroll = CreateFrame("ScrollFrame", nil, panel)
        scroll:SetPoint("TOPLEFT", 0, PAGE_TOP - TOP_SKIP)
        scroll:SetPoint("BOTTOMRIGHT", -SCROLL_GUTTER, 10)
        -- clip buttons and check boxes too (not only textures and texts)
        if scroll.SetClipsChildren then scroll:SetClipsChildren(true) end
        local page = CreateFrame("Frame", nil, scroll)
        page:SetSize(WIDTH, HEIGHT + PAGE_TOP - 10)
        scroll:SetScrollChild(page)
        page.scroll = scroll
        local bar = CreateFrame("Slider", nil, panel)
        bar:SetOrientation("VERTICAL")
        -- in the gutter right of the content, inside the window frame:
        -- a fine rail with diamond caps and a bronze capsule as thumb
        bar:SetWidth(12)
        bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", -8, -18)
        bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", -8, 18)
        local rail = bar:CreateTexture(nil, "BACKGROUND")
        rail:SetWidth(2)
        rail:SetPoint("TOP", 0, 0)
        rail:SetPoint("BOTTOM", 0, 0)
        rail:SetColorTexture(0.47, 0.36, 0.20, 1)
        for _, point in ipairs({ "TOP", "BOTTOM" }) do
            local cap = bar:CreateTexture(nil, "BORDER")
            cap:SetSize(12, 12)
            cap:SetPoint("CENTER", bar, point, 0, 0)
            cap:SetTexture(MEDIA .. "ScrollCap")
        end
        local thumb = bar:CreateTexture(nil, "ARTWORK")
        thumb:SetTexture(MEDIA .. "ScrollThumb")
        thumb:SetSize(10, 48)
        bar:SetThumbTexture(thumb)
        bar:SetValueStep(1)
        bar:Hide()
        bar:SetScript("OnValueChanged", function(_, v) scroll:SetVerticalScroll(v) end)
        page.scrollBar = bar
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local range = math.max(TOP_SKIP, (page:GetHeight() or 0) - (self:GetHeight() or 0))
            local v = math.max(TOP_SKIP, math.min(range, (self:GetVerticalScroll() or 0) - delta * 40))
            self:SetVerticalScroll(v)
            bar:SetValue(v)
        end)
        scroll:Hide()
        page:Hide()
        panel.pages[i] = page
    end
    panel.general = panel.pages[1] -- (older name, used by the edit-mode helpers)
    panel.ringUtilityRows, panel.barUtilityRows = {}, {}
    CreateGeneralPage(panel.pages[1])
    CreateRingPage(panel.pages[2])
    CreateBarPage(panel.pages[3])
    ns.OptionsSets.CreateSetsPage(panel.pages[4])
    ns.OptionsSets.CreateKeysPage(panel.pages[5])
    ns.OptionsProfiles.CreatePage(panel.pages[6])

    panel:SetScale(ns.Settings.ClampOptionsScale(ns.db.optionsScale))
    Options.ApplyFont()

    panel.notice = Text(panel, 12, { 1, 0.4, 0.3 })
    panel.notice:SetPoint("BOTTOM", panel, "BOTTOMLEFT", WIDTH / 2, 34)
    panel.notice:SetWidth(WIDTH - 40)

    panel:SetScript("OnHide", function()
        if ns.Ring.IsEditing() then SetEdit(false) end
        if panel.utilityPreview then
            panel.utilityPreview = nil
            ns.Ring.SetPreview(nil)
        end
    end)
    panel:SetScript("OnShow", function() Options.RefreshAll() end)
end

-- Reads every control from the settings again (window opened, profile switched).
function Options.RefreshAll()
    if not panel or not panel:IsShown() then return end
    RefreshCards()
    panel.slider:SetValue(ns.db.scale * 100)
    RefreshScale()
    Options.RefreshMode()
    panel.timers:SetChecked(ns.db.showTimers)
    panel.ranks:SetChecked(ns.db.showRanks)
    panel.tooltips:SetChecked(ns.db.showTooltips)
    panel.effect:SetChecked(ns.db.callEffect)
    panel.minimap:SetChecked(ns.db.minimap.show)
    panel.hideBar:SetChecked(ns.db.hideBlizzardTotemBar)
    panel.ringBanner.Refresh()
    Options.RefreshRingShow()
    Options.RefreshAfterCast()
    panel.barBanner.Refresh()
    Options.RefreshBarVisibility()
    panel.barScale.Refresh()
    panel.barGap.Refresh()
    Options.RefreshBarLayout()
    panel.barSetNames:SetChecked(ns.db.barSetNames)
    panel.barLogo:SetChecked(ns.db.barLogo ~= false)
    panel.windowScale.Refresh()
    panel.fontButtons.Select(ns.db.optionsFont)
    SetEdit(false)
    Options.RefreshUtility()
    Options.ShowPage(panel.page or 1)
end

-- Scroll bar of a page: only when the page is taller than the visible area.
local function UpdateScroll(page)
    local range = math.max(TOP_SKIP, (page:GetHeight() or 0) - (page.scroll:GetHeight() or 0))
    page.scrollBar:SetMinMaxValues(TOP_SKIP, range)
    page.scrollBar:SetShown(page:IsShown() and range - TOP_SKIP > 1)
    local v = page.scroll:GetVerticalScroll() or 0
    if v < TOP_SKIP or v > range then
        page.scroll:SetVerticalScroll(TOP_SKIP)
        page.scrollBar:SetValue(TOP_SKIP)
    end
end

--- Re-applies the chosen font to every text of the window.
function Options.ApplyFont()
    for _, fs in ipairs(texts) do
        if fs.fontSize then fs:SetFont(nil, fs.fontSize, fs.fontFlags) end
    end
end

--- Shows tab `index` and refreshes its content.
---@param index integer
function Options.ShowPage(index)
    panel.page = index
    for i, page in ipairs(panel.pages) do
        page.scroll:SetShown(i == index)
        page:SetShown(i == index)
        UpdateScroll(page)
    end
    for i, tab in ipairs(panel.tabs) do tab.glow:SetShown(i == index) end
    if index ~= 1 and ns.Ring.IsEditing() then SetEdit(false) end
    if index ~= 2 and panel.utilityPreview then
        panel.utilityPreview = nil
        ns.Ring.SetPreview(nil)
    end
    Notice("")
    if index == 4 then ns.OptionsSets.RefreshSets() end
    if index == 5 then ns.OptionsSets.RefreshKeys() end
    if index == 6 then ns.OptionsProfiles.Refresh() end
end

-- Shared helpers for the other option pages (Client/OptionsSets.lua).
Options.Text, Options.PlateButton, Options.Notice, Options.Info = Text, PlateButton, Notice, Info
Options.ChoiceButton, Options.Section, Options.WIDTH, Options.MUTED = ChoiceButton, Section, WIDTH, MUTED
Options.CheckBox, Options.Option = CheckBox, Option

--- Opens or closes the settings window.
function Options.Toggle()
    if not panel then Create() end
    panel:SetShown(not panel:IsShown())
end
