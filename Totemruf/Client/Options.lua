-- Client/Options.lua
-- The settings window (/totemruf): a side bar with the pages in groups, the
-- chosen page on the right and one help line below it.
--   Start                view, extra displays, overall look, content, check
--   Displays  2 Ring     every display page has the same order:
--             3 Bar        behavior -> look -> place -> utility spells
--             7 Shocks
--             8 Maelstrom
--   Totems    4 Sets     Client/OptionsSets.lua
--             5 Keys     Client/OptionsSets.lua
--   Addon     6 Profiles Client/OptionsProfiles.lua
--             9 General  what ring and bar show, game interface, window, help
--
-- Pages are made of blocks (Block) stacked by Flow: a block whose option has
-- no effect right now is left out, so a page only shows what counts. Choices
-- are one line of buttons; pointing at one explains it in the help line.
-- "Move" in the side bar unlocks every display at once.
--
-- Every page lives in a scroll frame; a scroll bar appears when a page is
-- taller than the window. The window itself is insecure; settings that touch
-- secure frames show a notice in combat and are applied after the fight.
local _, ns = ...

local Options = {}
ns.Options = Options

local L = ns.L
local MEDIA = ns.Themes.MEDIA
local Skin = ns.Skin
local FONT = "Fonts\\FRIZQT__.TTF"
local WIDTH, HEIGHT = 700, 700 -- page width, window height
local SIDE = 158     -- side bar left of the pages
local TOP, FOOT = 84, 46 -- title and intro above the page, help line below it
local TOP_SKIP = 46  -- pages start their content at y -56: they are scrolled by this much
local SCROLL_GUTTER = 20 -- extra window width on the right for the scroll bar
local MUTED = { 0.62, 0.65, 0.72 }   -- explanations (cool grey on night blue)
local TEXT = { 0.93, 0.90, 0.84 }    -- labels
local GOLD = { 1.00, 0.86, 0.55 }    -- titles and section headings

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
local function Text(parent, size, color, fixedFont)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local setFont = fs.SetFont
    fs.SetFont = function(self, _, fontSize, flags)
        self.fontSize, self.fontFlags = fontSize, flags
        return setFont(self, fixedFont or CurrentFont(), fontSize, flags)
    end
    texts[#texts + 1] = fs
    fs:SetFont(FONT, size, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetTextColor(unpack(color or TEXT))
    return fs
end

--- Heading: always the WoW font (Friz Quadrata) in gold, whatever the
--- font option says (titles and section headings).
local function Heading(parent, size)
    return Text(parent, size, GOLD, FONT)
end

--- Bronze plate button with a centered label.
local function PlateButton(parent, width, height, label, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    Skin.Set(b.bg, "SetTexture", "Plate")
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    Skin.Set(b.hl, "SetTexture", "Plate")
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
    Skin.Set(b.glow, "SetTexture", "PlateSelected")
    b.glow:SetAllPoints()
    b.glow:Hide()
    return b
end

-- Section banner: the diamond cap keeps its size, only the bar is stretched
-- (stretching the whole 256 px texture blurred the diamond on wide pages).
local HEADER_CAP = 40 / 256

--- Section header: diamond cap, stretched bar, label and an optional short
--- note on the right (the cap keeps its size so it never blurs).
---@param note? string what the section is about, in a few words
local function Section(page, x, y, label, width, note)
    width = width or 276
    local cap = page:CreateTexture(nil, "ARTWORK")
    cap:SetSize(40, 32)
    cap:SetPoint("TOPLEFT", x, y)
    Skin.Set(cap, "SetTexture", "Header")
    cap:SetTexCoord(0, HEADER_CAP, 0, 1)
    local bar = page:CreateTexture(nil, "ARTWORK")
    bar:SetSize(width - 40, 32)
    bar:SetPoint("LEFT", cap, "RIGHT", 0, 0)
    Skin.Set(bar, "SetTexture", "Header")
    bar:SetTexCoord(HEADER_CAP, 1, 0, 1)
    local t = Heading(page, 16)
    t:SetPoint("LEFT", cap, "LEFT", 12, 2)
    t:SetText(label)
    if note then
        local n = Text(page, 11, MUTED)
        n:SetPoint("RIGHT", bar, "RIGHT", -12, 2)
        n:SetText(note)
    end
end

--- Check box in the window style (24 px by default).
local function CheckBox(parent, size)
    local c = CreateFrame("CheckButton", nil, parent)
    c:SetSize(size or 24, size or 24)
    Skin.Set(c, "SetNormalTexture", "CheckBox")
    Skin.Set(c, "SetCheckedTexture", "CheckMarkThin")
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

--- Red notice line of the window (e.g. "not possible in combat").
local function Notice(msg)
    if not panel then return end
    panel.notice:SetText(msg or "")
    panel.help:SetShown(not msg or msg == "")
end

--- Help line below the page: explains what the mouse points at; nil = the
--- general hint (or what to do in move mode).
local function Help(text)
    -- pages without blocks (sets, keys, profiles) explain themselves
    local hint = panel.pages[panel.page or 1].blocks and L.HELP_HOVER or ""
    panel.help:SetText(text or (panel.moving and L.COMBAT_MOVE_DESC) or hint)
end

--- Explains `text` in the help line while the mouse is over `frame`.
local function Explain(frame, text)
    if not text then return end
    frame:SetScript("OnEnter", function()
        Notice("")
        Help(text)
    end)
    frame:SetScript("OnLeave", function() Help(nil) end)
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
        Skin.Set(c, "SetNormalTexture", "Radio")
        Skin.Set(c, "SetCheckedTexture", "RadioDot")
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
    return buttons, y - BLOCK_GAP
end

-- One line per setting: the label on the left, its buttons or slider from
-- CHOICE_X on.
local CHOICE_X = C1 + 130
local LINE = 38

--- Label of a one-line setting.
local function LineLabel(page, y, label)
    local t = Text(page, 14)
    t:SetPoint("LEFT", page, "TOPLEFT", C1 + 4, y - 17)
    t:SetText(label)
end

--- Exclusive choices as plate buttons in one line; pointing at a button
--- explains it in the help line.
---@param title string label left of the buttons
---@param specs { [1]: string, [2]: string, [3]: string|nil }[] value, name, explanation
---@param onPick fun(value: string)
---@param width number button width
---@param anyTime? boolean true = also works in combat
---@return table buttons with Select(value)
---@return number y below the line
local function InlineChoice(page, y, title, specs, onPick, width, anyTime)
    local buttons = { block = page }
    LineLabel(page, y, title)
    for i, spec in ipairs(specs) do
        local b = ChoiceButton(page, width, 30, spec[2], function()
            if not anyTime and InCombatLockdown() then
                Notice(L.OPTIONS_COMBAT)
                return
            end
            onPick(spec[1])
        end, 13)
        b:SetPoint("TOPLEFT", CHOICE_X + (i - 1) * (width + 8), y - 2)
        b.value, b.desc = spec[1], spec[3]
        Explain(b, spec[3])
        buttons[i] = b
    end
    function buttons.Select(value)
        buttons.value = value
        for _, b in ipairs(buttons) do b.glow:SetShown(b.value == value) end
    end
    return buttons, y - LINE
end

--- Slider in one line, its value to the right; get/set in slider units.
---@return table slider with Refresh()
---@return number y below the line
local function InlineSlider(page, y, label, min, max, step, format, get, set)
    LineLabel(page, y, label)
    local slider = CreateFrame("Slider", nil, page)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(260, 18)
    slider:SetPoint("LEFT", page, "TOPLEFT", CHOICE_X, y - 17)
    slider:SetMinMaxValues(min, max)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    Skin.Set(track, "SetTexture", "SliderTrack")
    Skin.Set(slider, "SetThumbTexture", "SliderThumb")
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
    return slider, y - LINE
end

--- Color in one line: suggested colors and a button for any other color
--- (the game's color picker, where the client has it).
---@param colors { key: string, hex: string }[]
---@param get fun(): string "RRGGBB"
---@param set fun(hex: string)
---@return table buttons with Refresh()
---@return number y below the line
local function InlineColor(page, y, title, colors, get, set)
    local buttons = { block = page }
    LineLabel(page, y, title)
    local function Swatch(b, width)
        b.color = b:CreateTexture(nil, "ARTWORK", nil, 2)
        b.color:SetPoint("LEFT", 9, 0)
        b.color:SetSize(width, 12)
    end
    local function Pick(hex)
        if hex ~= get() then set(hex) end
        buttons.Refresh()
    end
    for i, spec in ipairs(colors) do
        local b = ChoiceButton(page, 44, 30, "", function() Pick(spec.hex) end)
        b:SetPoint("TOPLEFT", CHOICE_X + (i - 1) * 50, y - 2)
        Swatch(b, 26)
        b.color:SetColorTexture(ns.Combat.ColorRGB(spec.hex))
        b.value = spec.hex
        Explain(b, L["COLOR_" .. spec.key])
        buttons[i] = b
    end
    local picker = ColorPickerFrame
    if picker and picker.SetupColorPickerAndShow then
        buttons.own = ChoiceButton(page, 130, 30, L.COLOR_OWN, function()
            local before = get()
            local r, g, b = ns.Combat.ColorRGB(before)
            picker:SetupColorPickerAndShow({
                r = r, g = g, b = b, hasOpacity = false,
                swatchFunc = function() Pick(ns.Combat.ColorHex(picker:GetColorRGB())) end,
                cancelFunc = function() Pick(before) end,
            })
        end, 13)
        buttons.own:SetPoint("TOPLEFT", CHOICE_X + #colors * 50, y - 2)
        buttons.own.text:SetPoint("CENTER", 12, 1)
        Swatch(buttons.own, 18)
        Explain(buttons.own, L.COLOR_OWN_DESC)
    end
    function buttons.Refresh()
        local hex, known = get(), false
        for _, b in ipairs(buttons) do
            b.glow:SetShown(b.value == hex)
            known = known or b.value == hex
        end
        if buttons.own then
            buttons.own.glow:SetShown(not known)
            buttons.own.color:SetColorTexture(ns.Combat.ColorRGB(hex))
        end
    end
    return buttons, y - LINE
end

-- Blocks ----------------------------------------------------------------------------

--- Adds a block to a page: a part that is shown or left out as a whole.
---@param page table
---@param visible (fun(): boolean)|nil nil = always shown
---@param build fun(block: table): number fills the block from y 0 down, returns the y below it
---@return table block
local function Block(page, visible, build)
    local b = CreateFrame("Frame", nil, page)
    b.visible = visible
    b.height = -build(b)
    b:SetSize(WIDTH, math.max(1, b.height))
    page.blocks = page.blocks or {}
    page.blocks[#page.blocks + 1] = b
    return b
end

--- A block with only a section header.
local function Head(page, label, visible, note)
    return Block(page, visible, function(b)
        Section(b, COL1, 0, label, FULLW, note)
        return -SECTION_GAP
    end)
end

--- Space below a section.
local function Gap(page, visible)
    return Block(page, visible, function() return -BLOCK_GAP end)
end

--- Stacks the visible blocks of a page.
local function Flow(page)
    local y = -56
    for _, b in ipairs(page.blocks) do
        local on = not b.visible or b.visible()
        b:SetShown(on)
        if on then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 0, y)
            y = y - b.height
        end
    end
    page:SetHeight(math.max(page.minHeight, -y))
    Options.UpdateScroll(page)
end

--- Shows what counts now on every page, and which displays are on.
function Options.Reflow()
    if not panel or not panel.ready then return end
    for _, page in ipairs(panel.pages) do
        if page.blocks then Flow(page) end
    end
    local on = { [2] = ns.db.theme == "runes", [3] = ns.db.theme == "bar", [7] = ns.db.shockBar, [8] = ns.db.maelstrom }
    for index, tab in ipairs(panel.tabs) do
        if tab.state then
            tab.state:SetText(on[index] and L.STATE_ON or L.STATE_OFF)
            if on[index] then tab.state:SetTextColor(0.55, 0.86, 0.47) else tab.state:SetTextColor(0.40, 0.43, 0.50) end
        end
    end
end

-- General --------------------------------------------------------------------------

--- Marks the card of the active design.
local function RefreshCards()
    for _, card in ipairs(panel.cards) do
        local selected = card.themeKey == ns.db.theme
        Skin.Set(card.bg, "SetTexture", selected and "CardSelected" or "Card")
        card.check:SetShown(selected)
        card.label:SetTextColor(unpack(selected and GOLD or TEXT))
    end
end

--- Move mode for every shown display at once. Ending it keeps the new places.
---@param on boolean
---@param discard? boolean true = ring and bar go back to the saved place
local function SetMove(on, discard)
    if on and InCombatLockdown() then
        Notice(L.OPTIONS_COMBAT)
        return
    end
    if on == (panel.moving or false) then return end
    panel.moving = on
    if on then
        ns.Ring.SetEditMode(true)
    elseif ns.Ring.IsEditing() then
        if not discard then
            local x, y = ns.Ring.DisplayOffset()
            if ns.Ring.GetMode() ~= "bar" or not ns.Bar.SavePosition(x, y) then
                ns.db.position.x = math.floor(x + 0.5)
                ns.db.position.y = math.floor(y + 0.5)
            end
        end
        ns.Ring.SetEditMode(false)
    end
    ns.CombatUI.SetMoving(on)
    panel.move.text:SetText(on and L.COMBAT_MOVE_DONE or L.COMBAT_MOVE)
    panel.move.glow:SetShown(on)
    Notice("")
    Help(nil)
end

--- Puts a display back to its default place.
---@param what string "ring" | "bar" | "shock" | "maelstrom"
local function ResetPlace(what)
    if InCombatLockdown() then
        Notice(L.OPTIONS_COMBAT)
        return
    end
    SetMove(false)
    if what == "shock" or what == "maelstrom" then
        ns.CombatUI.ResetPosition(what)
        return
    end
    local place = what == "bar" and ns.Looks.BarPlace(ns.db) or "row"
    if place == "arc" then
        local d = ns.Looks.DEFAULT_BAR_ARC_POSITION
        ns.db.barArcPosition = { x = d.x, y = d.y }
    elseif place == "player" then
        ns.db.barDockOffset = { x = 0, y = 0 }
    else
        ns.db.position.x, ns.db.position.y = 0, 0
    end
    ns.Ring.ApplyPosition(ns.db)
end

--- Line "Position" of a display page: reset (moving: "Move" in the side bar).
---@return number y below the line
local function PositionLine(page, y, what)
    LineLabel(page, y, L.OPTIONS_POSITION)
    local reset = ChoiceButton(page, 160, 30, L.COMBAT_RESET, function() ResetPlace(what) end, 13)
    reset:SetPoint("TOPLEFT", CHOICE_X, y - 2)
    Explain(reset, L.COMBAT_RESET_DESC)
    panel.resetButtons[what] = reset
    return y - LINE
end

--- Switches the view between ring and bar.
local function SetTheme(key)
    SetMove(false)
    ns.db.theme = key
    RefreshCards()
    if not ns.ApplyTheme() then Notice(L.OPTIONS_COMBAT) end
    Options.Reflow()
end

--- Design card (preview picture, name, check mark); a click picks the design.
local function CreateCard(page, index, theme)
    local card = CreateFrame("Button", nil, page)
    card:SetSize(124, 150)
    card:SetPoint("TOPLEFT", page, "TOPLEFT", C1 - 6 + (index - 1) * 140, -40)
    card.themeKey = theme.key
    card.bg = card:CreateTexture(nil, "BACKGROUND")
    card.bg:SetAllPoints()
    card.preview = card:CreateTexture(nil, "ARTWORK")
    card.preview:SetSize(96, 96)
    card.preview:SetPoint("TOP", 0, -12)
    card.preview:SetTexture(theme.preview)
    card.label = Text(card, 15)
    card.label:SetPoint("BOTTOM", 0, 16)
    card.label:SetText(L[theme.labelKey])
    card.check = card:CreateTexture(nil, "OVERLAY")
    card.check:SetSize(20, 20)
    card.check:SetPoint("TOPRIGHT", -9, -9)
    Skin.Set(card.check, "SetTexture", "CheckMarkThin")
    card:SetScript("OnClick", function() SetTheme(theme.key) end)
    return card
end

--- Names of the styles for the choices on the pages Ring, Bar and Combat.
local function StyleSpecs()
    return {
        { "bronze", L.STYLE_BRONZE, L.STYLE_BRONZE_DESC },
        { "dark", L.STYLE_DARK, L.STYLE_DARK_DESC },
        { "night", L.STYLE_NIGHT, L.STYLE_NIGHT_DESC },
        { "native", L.STYLE_NATIVE, L.STYLE_NATIVE_DESC },
        { "mist", L.STYLE_MIST, L.STYLE_MIST_DESC },
    }
end

--- Applies every look setting (out of combat): ring, bar with its layout,
--- combat displays; then reads the controls of all pages again.
local function ApplyLooks()
    SetMove(false)
    ns.Ring.Refresh()
    ns.RebuildTotems()
    ns.CombatUI.Apply()
    ns.Ring.ApplyPosition(ns.db)
    Options.RefreshLooks()
end

--- Selects styles and places on every page.
function Options.RefreshLooks()
    if not panel then return end
    Options.RefreshMode()
    panel.ringStyle.Select(ns.db.style)
    Options.RefreshBarLayout()
    Options.RefreshCombat()
    Options.Reflow()
end

--- Selects the active display mode (classic / sets) and the preset.
function Options.RefreshMode()
    if not panel then return end
    panel.modeButtons.Select(ns.charDB.displayMode)
    local preset = ns.Looks.CurrentPreset(ns.db)
    panel.styleButtons.Select(preset)
    local text = L.LOOK_OWN_MIX
    for _, b in ipairs(panel.styleButtons) do
        if b.value == preset then text = b.desc end
    end
    panel.lookText:SetText(text)
    panel.plainDark:SetChecked(ns.db.plainDark and true or false)
end

--- True when a display wears a style that can do without borders.
local function HasBorders()
    local HasBorder = ns.Looks.HasBorderOption
    return HasBorder(ns.db.style) or HasBorder(ns.db.barStyle) or HasBorder(ns.db.shockStyle)
end

--- Key, active set and the "switches automatically" note of the quick check.
function Options.RefreshReady()
    if not panel then return end
    local key = GetBindingKey("CLICK TotemrufSelectButton:LeftButton")
    if key then
        panel.readyKey:SetText(GetBindingText and GetBindingText(key) or key)
        panel.readyKey:SetTextColor(0.55, 0.86, 0.47)
    else
        panel.readyKey:SetText(L.READY_KEY_NONE)
        panel.readyKey:SetTextColor(1, 0.5, 0.4)
    end
    local name = ns.ActiveSetName and ns.ActiveSetName()
    local text = name or L.READY_NO_SET
    if name and ns.charDB.autoSwitch then text = text .. " " .. L.READY_AUTO end
    panel.readySet:SetText(text)
end

--- Applies the combat displays; a notice when it waits for the end of the fight.
local function ApplyCombat()
    if not ns.CombatUI.Apply() then Notice(L.OPTIONS_COMBAT) end
    -- a compact bar at the player frame makes room for the Maelstrom display
    if ns.Looks.BarPlace(ns.db) == "player" then ns.Ring.ApplyPosition(ns.db) end
    Options.RefreshLooks()
end

--- Switches a combat display on or off ("shockBar" | "maelstrom").
local function ToggleDisplay(key)
    return function(on)
        SetMove(false)
        ns.db[key] = on
        ApplyCombat()
    end
end

--- Page "Start": view, extra displays, overall look, content, quick check.
local function CreateStartPage(page)
    Block(page, nil, function(b)
        -- left: ring or bar; right: what else is on the screen
        Section(b, COL1, 0, L.OPTIONS_DESIGN, COLW)
        panel.cards = {}
        for i, theme in ipairs(ns.Themes.List()) do
            if i <= 2 then panel.cards[i] = CreateCard(b, i, theme) end
        end
        Section(b, COL2, 0, L.SECTION_EXTRA, COLW)
        panel.startShock = Option(b, C2, -50, L.SECTION_SHOCKS, L.START_SHOCKS_DESC, ToggleDisplay("shockBar"))
        panel.startMaelstrom = Option(b, C2, -110, L.SECTION_MAELSTROM, L.START_MAELSTROM_DESC, ToggleDisplay("maelstrom"))
        return -204
    end)

    -- a click sets style and place of every display at once
    Head(page, L.SECTION_LOOK, nil, L.NOTE_STYLE)
    Block(page, nil, function(b)
        local specs = {
            { "bronze", L.STYLE_BRONZE, L.STYLE_BRONZE_DESC },
            { "dark", L.STYLE_DARK, L.STYLE_DARK_DESC },
            { "night", L.STYLE_NIGHT, L.STYLE_NIGHT_DESC },
            { "native", L.STYLE_NATIVE, L.LOOK_NATIVE_DESC },
            { "mist", L.STYLE_MIST, L.LOOK_MIST_DESC },
            { "frame", L.LOOK_FRAME, L.LOOK_FRAME_DESC },
        }
        local buttons = InlineChoice(b, 0, "", specs, function(value)
            ns.Looks.ApplyPreset(ns.db, value)
            ApplyLooks()
        end, 102)
        -- no label here: the line starts at the left
        for i, button in ipairs(buttons) do
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", C1 + 4 + (i - 1) * 108, -2)
        end
        panel.styleButtons = buttons
        panel.lookText = Text(b, 12, MUTED)
        panel.lookText:SetPoint("TOPLEFT", C1 + 8, -40)
        panel.lookText:SetWidth(FULLW - 40)
        panel.lookText:SetJustifyH("LEFT")
        return -62
    end)
    Block(page, HasBorders, function(b)
        panel.plainDark = RowOption(b, 0, L.OPTIONS_PLAIN_DARK, L.OPTIONS_PLAIN_DARK_DESC, function(on)
            ns.db.plainDark = on
            ns.Ring.Refresh()
            ns.Bar.ApplyStyle()
            ns.CombatUI.ApplyLook()
        end)
        return -ROW
    end)
    Gap(page)

    -- by element or own sets
    Head(page, L.SECTION_DISPLAY, nil, L.NOTE_CONTENT)
    Block(page, nil, function(b)
        local y
        panel.modeButtons, y = RadioGroup(b, 0, nil, {
            { "classic", L.SETS_CLASSIC, L.MODE_CLASSIC_DESC },
            { "sets", L.SETS_SETS, L.MODE_SETS_DESC },
        }, function(value)
            ns.charDB.displayMode = value
            ns.ApplyTheme()
            Options.RefreshMode()
        end)
        return y
    end)

    -- the key that opens ring / bar and the active set at a glance
    Head(page, L.SECTION_READY, nil, L.NOTE_READY)
    Block(page, nil, function(b)
        local function ReadyLine(lineY, label)
            local l = Text(b, 14)
            l:SetPoint("TOPLEFT", C1 + 4, lineY)
            l:SetText(label)
            local value = Text(b, 14)
            value:SetPoint("TOPLEFT", C1 + 220, lineY)
            value:SetWidth(WIDTH - 30 - 170 - 12 - C1 - 220)
            value:SetJustifyH("LEFT")
            value:SetWordWrap(false)
            return value
        end
        panel.readyKey = ReadyLine(-2, L.READY_KEY)
        panel.readySet = ReadyLine(-26, L.READY_SET)
        panel.readySet:SetTextColor(1, 0.85, 0.4)
        local keys = PlateButton(b, 170, 34, L.READY_KEYS_BUTTON, function() Options.ShowPage(5) end)
        keys.text:SetFont(FONT, 13, "")
        keys:SetPoint("TOPLEFT", WIDTH - 30 - 170, -2)
        return -48
    end)
end

--- Page "General": what ring and bar show, game interface, this window, help.
local function CreateGeneralPage(page)
    Head(page, L.SECTION_SHOW)
    Block(page, nil, function(b)
        panel.timers = RowOption(b, 0, L.OPTIONS_TIMERS, L.OPTIONS_TIMERS_DESC, function(on)
            ns.db.showTimers = on
            ns.Ring.UpdateTimers()
            ns.Bar.UpdateTimers()
        end)
        panel.rangeGray = RowOption(b, -ROW, L.OPTIONS_RANGE_GRAY, L.OPTIONS_RANGE_GRAY_DESC, function(on)
            ns.db.rangeGray = on
            ns.Ring.UpdateTimers()
            ns.Bar.UpdateTimers()
        end)
        panel.ranks = RowOption(b, -2 * ROW, L.OPTIONS_RANKS, L.OPTIONS_RANKS_DESC, function(on)
            ns.db.showRanks = on
            ns.RebuildTotems()
            if InCombatLockdown() then Notice(L.OPTIONS_COMBAT) end
        end)
        panel.tooltips = RowOption(b, -3 * ROW, L.OPTIONS_TOOLTIPS, L.OPTIONS_TOOLTIPS_DESC, function(on)
            ns.db.showTooltips = on
        end)
        panel.effect = RowOption(b, -4 * ROW, L.OPTIONS_EFFECT, L.OPTIONS_EFFECT_DESC, function(on)
            ns.db.callEffect = on
            if on then ns.Effects.Play() end
        end)
        -- element pictures in the first ring and on the bar tiles
        local y
        panel.elementIcons, y = InlineChoice(b, -5 * ROW - 2, L.OPTIONS_ELEMENT_ICONS, {
            { "auto", L.ELEMENT_ICONS_AUTO, L.ELEMENT_ICONS_AUTO_DESC },
            { "symbol", L.ELEMENT_ICONS_SYMBOL, L.ELEMENT_ICONS_SYMBOL_DESC },
            { "spell", L.ELEMENT_ICONS_SPELL, L.ELEMENT_ICONS_SPELL_DESC },
        }, function(value)
            ns.db.elementIcons = value
            ns.RebuildTotems()
            ns.Ring.Refresh()
            panel.elementIcons.Select(value)
        end, 160)
        return y - BLOCK_GAP
    end)

    Head(page, L.OPTIONS_INTERFACE)
    Block(page, nil, function(b)
        panel.minimap = RowOption(b, 0, L.OPTIONS_MINIMAP, L.OPTIONS_MINIMAP_DESC, function(on)
            ns.db.minimap.show = on
            ns.MinimapButton.Apply()
        end)
        panel.hideBar = RowOption(b, -ROW, L.OPTIONS_HIDE_TOTEMBAR, L.OPTIONS_HIDE_TOTEMBAR_DESC, function(on)
            ns.db.hideBlizzardTotemBar = on
            if not ns.ApplyBlizzardTotemBar() then Notice(L.OPTIONS_COMBAT) end
        end)
        return -2 * ROW - BLOCK_GAP
    end)

    -- language (the same as "/totemruf language"), font and size
    Head(page, L.SECTION_WINDOW, nil, L.NOTE_WINDOW)
    Block(page, nil, function(b)
        local y
        panel.languageButtons, y = InlineChoice(b, 0, L.SECTION_LANGUAGE, {
            { "auto", L.LANGUAGE_AUTO, L.LANGUAGE_DESC },
            { "deDE", "Deutsch", L.LANGUAGE_DESC },
            { "enUS", "English", L.LANGUAGE_DESC },
        }, function(value)
            ns.db.language = value
            ns.SetLanguage(value)
            panel.languageButtons.Select(value)
        end, 160)
        local fonts = {}
        for _, f in ipairs(ns.Settings.FONTS) do fonts[#fonts + 1] = { f.key, f.label, L["FONT_DESC_" .. f.key] } end
        panel.fontButtons, y = InlineChoice(b, y, L.OPTIONS_WINDOW_FONT, fonts, function(value)
            ns.db.optionsFont = value
            Options.ApplyFont()
            panel.fontButtons.Select(value)
        end, 122)
        panel.windowScale, y = InlineSlider(b, y, L.OPTIONS_WINDOW_SIZE, 70, 130, 5, "%d %%",
            function() return math.floor(ns.Settings.ClampOptionsScale(ns.db.optionsScale) * 100 + 0.5) end,
            function(v)
                -- applied when the mouse is released: scaling while dragging moves
                -- the slider under the mouse and makes the value jump
                ns.db.optionsScale = ns.Settings.ClampOptionsScale(v / 100)
            end)
        panel.windowScale:SetScript("OnMouseUp", function()
            panel:SetScale(ns.Settings.ClampOptionsScale(ns.db.optionsScale))
        end)
        return y - BLOCK_GAP
    end)

    -- the diagnostic report for bug reports
    Head(page, L.SECTION_HELP, nil, "Totemruf " .. ns.Version())
    Block(page, nil, function(b)
        local report = PlateButton(b, 270, 34, L.HELP_INFO, function() ns.PrintInfo() end)
        report.text:SetFont(FONT, 13, "")
        report:SetPoint("TOPLEFT", C1, 0)
        local desc = Text(b, 11, MUTED)
        desc:SetPoint("LEFT", report, "RIGHT", 14, 0)
        desc:SetWidth(WIDTH - 30 - C1 - 270 - 14)
        desc:SetJustifyH("LEFT")
        desc:SetText(L.HELP_INFO_DESC)
        return -48
    end)
end

-- Combat displays ----------------------------------------------------------------

--- Specs of the choice "Where" (shock bar and Maelstrom display).
local function PlaceSpecs(castbar, player)
    return {
        { "free", L.PLACE_FREE, L.PLACE_FREE_DESC },
        { "castbar", L.PLACE_CASTBAR, castbar },
        { "player", L.PLACE_PLAYER, player },
    }
end

--- Page "Shocks".
local function CreateShockPage(page)
    local function On() return ns.db.shockBar end
    Head(page, L.SECTION_BEHAVIOR)
    Block(page, nil, function(b)
        panel.shockShow = RowOption(b, 0, L.OPTIONS_SHOCK_SHOW, L.OPTIONS_SHOCK_SHOW_DESC, ToggleDisplay("shockBar"))
        return -ROW
    end)
    Block(page, On, function(b)
        panel.shockCombat = RowOption(b, 0, L.OPTIONS_COMBAT_ONLY, L.OPTIONS_COMBAT_ONLY_DESC, function(on)
            ns.db.shockCombatOnly = on
            ApplyCombat()
        end)
        return -ROW
    end)
    Gap(page)

    Head(page, L.SECTION_APPEARANCE, On)
    Block(page, On, function(b)
        local y
        panel.shockStyle, y = InlineChoice(b, 0, L.OPTIONS_STYLE, StyleSpecs(), function(value)
            ns.db.shockStyle = value
            ns.CombatUI.ApplyLook()
            Options.RefreshLooks()
        end, 96, true)
        return y
    end)
    -- the frameless style is always round
    Block(page, function() return On() and ns.db.shockStyle ~= "mist" end, function(b)
        local y
        panel.shockShape, y = InlineChoice(b, 0, L.OPTIONS_SHAPE, {
            { "round", L.SHAPE_ROUND, L.SHAPE_ROUND_DESC },
            { "square", L.SHAPE_SQUARE, L.SHAPE_SQUARE_DESC },
        }, function(value)
            ns.db.shockShape = value
            ns.CombatUI.ApplyLook()
            Options.RefreshLooks()
        end, 160, true)
        return y
    end)
    Block(page, On, function(b)
        local y
        panel.shockForm, y = InlineChoice(b, 0, L.OPTIONS_ARRANGEMENT, {
            { "row", L.SHOCK_ROW, L.SHOCK_ROW_DESC },
            { "arc", L.SHOCK_ARC, L.SHOCK_ARC_DESC },
        }, function(value)
            SetMove(false)
            ns.db.shockForm = value
            ApplyCombat()
        end, 160)
        return y - BLOCK_GAP
    end)

    Head(page, L.OPTIONS_PLACE, On)
    Block(page, On, function(b)
        local y
        panel.shockPlace, y = InlineChoice(b, 0, L.OPTIONS_WHERE, PlaceSpecs(L.SHOCK_CASTBAR_DESC, L.SHOCK_PLAYER_DESC),
            function(value)
                SetMove(false)
                ns.db.shockPlace = value
                ns.db.shockDockOffset = { x = 0, y = 0 }
                ApplyCombat()
            end, 160)
        return PositionLine(b, y, "shock")
    end)
end

--- Page "Maelstrom".
local function CreateMaelstromPage(page)
    local function On() return ns.db.maelstrom end
    Head(page, L.SECTION_BEHAVIOR)
    Block(page, nil, function(b)
        panel.maelstromShow = RowOption(b, 0, L.OPTIONS_MAELSTROM_SHOW, L.OPTIONS_MAELSTROM_SHOW_DESC,
            ToggleDisplay("maelstrom"))
        return -ROW
    end)
    Block(page, On, function(b)
        panel.maelstromCombat = RowOption(b, 0, L.OPTIONS_COMBAT_ONLY, L.OPTIONS_COMBAT_ONLY_DESC, function(on)
            ns.db.maelstromCombatOnly = on
            ApplyCombat()
        end)
        return -ROW
    end)
    Gap(page)

    Head(page, L.SECTION_APPEARANCE, On)
    Block(page, On, function(b)
        local y
        panel.maelstromForm, y = InlineChoice(b, 0, L.OPTIONS_FORM, {
            { "dots", L.FORM_DOTS, L.FORM_DOTS_DESC },
            { "ring", L.FORM_RING, L.FORM_RING_DESC },
            { "bar", L.FORM_BAR, L.FORM_BAR_DESC },
            { "segments", L.FORM_SEGMENTS, L.FORM_SEGMENTS_DESC },
            { "arc", L.FORM_ARC, L.FORM_ARC_DESC },
        }, function(value)
            SetMove(false)
            ns.db.maelstromForm = value
            ApplyCombat()
        end, 96)
        panel.maelstromColor, y = InlineColor(b, y, L.OPTIONS_FULL_COLOR, ns.Combat.FULL_COLORS,
            function() return ns.db.maelstromColor end, function(hex)
                ns.db.maelstromColor = hex
                if not ns.CombatUI.ApplyColor() then Notice(L.OPTIONS_COMBAT) end
            end)
        return y - BLOCK_GAP
    end)

    Head(page, L.OPTIONS_PLACE, On)
    -- the arc always stands beside the character
    Block(page, function() return On() and ns.db.maelstromForm ~= "arc" end, function(b)
        local y
        panel.maelstromPlace, y = InlineChoice(b, 0, L.OPTIONS_WHERE,
            PlaceSpecs(L.MAELSTROM_CASTBAR_DESC, L.MAELSTROM_PLAYER_DESC), function(value)
                SetMove(false)
                ns.db.maelstromPlace = value
                ns.db.maelstromDockOffset = { x = 0, y = 0 }
                ApplyCombat()
            end, 160)
        return y
    end)
    Block(page, On, function(b) return PositionLine(b, 0, "maelstrom") end)
end

--- Reads the pages of the combat displays from the settings.
function Options.RefreshCombat()
    if not panel then return end
    panel.startShock:SetChecked(ns.db.shockBar)
    panel.startMaelstrom:SetChecked(ns.db.maelstrom)
    panel.shockShow:SetChecked(ns.db.shockBar)
    panel.shockCombat:SetChecked(ns.db.shockCombatOnly)
    panel.shockStyle.Select(ns.db.shockStyle)
    panel.shockShape.Select(ns.db.shockShape)
    panel.shockForm.Select(ns.db.shockForm)
    panel.shockPlace.Select(ns.db.shockPlace)
    panel.maelstromShow:SetChecked(ns.db.maelstrom)
    panel.maelstromCombat:SetChecked(ns.db.maelstromCombatOnly)
    panel.maelstromForm.Select(ns.db.maelstromForm)
    panel.maelstromColor.Refresh()
    panel.maelstromPlace.Select(ns.Looks.MaelstromPlace(ns.db))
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
local UTIL_TOP = -SECTION_GAP -- first row, below the section header
local NAME_X = C1 + 4 + 24 + 10 -- where option and choice labels start

--- Round spell icon in a bronze ring.
local function UtilityIcon(page)
    local icon = page:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    ns.RoundIcon(icon)
    local ring = page:CreateTexture(nil, "OVERLAY")
    ring:SetSize(30, 30)
    ring:SetPoint("CENTER", icon, "CENTER")
    Skin.Set(ring, "SetTexture", "IconRing")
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
    local page = panel.ringUtility
    local y = UTIL_TOP - (i - 1) * UTIL_ROW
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
    Skin.Set(track, "SetTexture", "SliderTrack")
    Skin.Set(row.slider, "SetThumbTexture", "SliderThumb")
    row.slider:GetThumbTexture():SetSize(22, 22)
    row.value = Text(page, 14)
    row.value:SetPoint("LEFT", row.slider, "RIGHT", 14, 0)
    Explain(row.slider, L.UTILITY_HINT_RING)
    row.parts = { row.icon, row.ring, row.name, row.check, row.slider, row.value }
    panel.ringUtilityRows[i] = row
    return row
end

--- Utility row `i` of the bar page (show).
local function BarUtilityRow(i)
    local row = panel.barUtilityRows[i]
    if row then return row end
    row = UtilityBase(panel.barUtility, UTIL_TOP - (i - 1) * UTIL_ROW)
    row.parts = { row.icon, row.ring, row.name, row.check }
    panel.barUtilityRows[i] = row
    return row
end

--- Fills the utility rows of the ring and bar pages from the settings.
function Options.RefreshUtility()
    if not panel then return end
    local list = ns.utility or {}
    -- the blocks are as tall as their rows (Options.Reflow follows below)
    for _, block in ipairs({ panel.ringUtility, panel.barUtility }) do
        block.height = -UTIL_TOP + math.min(3, #list) * UTIL_ROW
    end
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
    Options.Reflow()
end

--- The utility spells have a section as soon as one is learned.
local function HasUtility() return #(ns.utility or {}) > 0 end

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

--- Block on top of the ring and bar page while the other view is in use.
local function OtherView(page, themeKey, text, label)
    return Block(page, function() return ns.db.theme ~= themeKey end, function(b)
        local back = b:CreateTexture(nil, "BACKGROUND")
        back:SetPoint("TOPLEFT", COL1 + 10, 2)
        back:SetSize(FULLW - 10, 42)
        Skin.Color(back, { 0.24, 0.19, 0.11, 0.75 }, { 0.12, 0.16, 0.24, 0.9 })
        b.use = PlateButton(b, 170, 30, label, function() SetTheme(themeKey) end)
        b.use.text:SetFont(FONT, 13, "")
        b.use:SetPoint("TOPLEFT", WIDTH - 22 - 170, -4)
        local t = Text(b, 12, TEXT)
        t:SetPoint("LEFT", b, "TOPLEFT", COL1 + 22, -19)
        t:SetWidth(FULLW - 220)
        t:SetJustifyH("LEFT")
        t:SetText(text)
        return -54
    end)
end

--- Page "Ring".
local function CreateRingPage(page)
    panel.ringBanner = OtherView(page, "runes", L.BANNER_RING, L.BANNER_USE_RING)

    Head(page, L.SECTION_BEHAVIOR)
    Block(page, nil, function(b)
        local y
        panel.ringShowButtons, y = InlineChoice(b, 0, L.OPTIONS_VISIBLE, {
            { "key", L.RING_SHOW_KEY, L.RING_SHOW_KEY_DESC },
            { "hover", L.RING_SHOW_HOVER, L.RING_SHOW_HOVER_DESC },
            { "always", L.RING_SHOW_ALWAYS, L.RING_SHOW_ALWAYS_DESC },
        }, function(value)
            SetMove(false)
            ns.db.alwaysShow = value ~= "key"
            ns.db.ringHover = value == "hover"
            ns.ApplyTheme()
            Options.RefreshRingShow()
        end, 160)
        panel.ringKey = Text(b, 12, { 1, 0.85, 0.4 })
        panel.ringKey:SetPoint("TOPLEFT", CHOICE_X + 4, y)
        y = y - 24
        panel.afterCastButtons, y = InlineChoice(b, y, L.OPTIONS_AFTER_CAST, {
            { "return", L.OPTIONS_AFTER_RETURN, L.AFTER_RETURN_DESC },
            { "stay", L.OPTIONS_AFTER_STAY, L.AFTER_STAY_DESC },
        }, function(value)
            ns.db.afterCast = value
            ns.ApplyTheme()
            Options.RefreshAfterCast()
        end, 160)
        return y - BLOCK_GAP
    end)

    Head(page, L.SECTION_APPEARANCE)
    Block(page, nil, function(b)
        local y
        -- only looks, so it also switches in combat
        panel.ringStyle, y = InlineChoice(b, 0, L.OPTIONS_STYLE, StyleSpecs(), function(value)
            ns.db.style = value
            ns.Ring.Refresh()
            Options.RefreshLooks()
        end, 96, true)
        panel.ringScale, y = InlineSlider(b, y, L.OPTIONS_SCALE, ns.Settings.MIN_SCALE * 100, ns.Settings.MAX_SCALE * 100,
            5, "%d %%", function() return math.floor(ns.db.scale * 100 + 0.5) end,
            function(v)
                SetMove(false)
                ns.db.scale = ns.Settings.ClampScale(v / 100)
                if not ns.Ring.ApplyPosition(ns.db) then Notice(L.OPTIONS_COMBAT) end
            end)
        return y - BLOCK_GAP
    end)

    local function Active() return ns.db.theme == "runes" end
    Head(page, L.OPTIONS_PLACE, Active)
    Block(page, Active, function(b) return PositionLine(b, 0, "ring") - BLOCK_GAP end)

    panel.ringUtility = Block(page, HasUtility, function(b)
        Section(b, COL1, 0, L.RING_UTILITY, FULLW, L.UTILITY_ANGLE)
        return UTIL_TOP - 3 * UTIL_ROW
    end)
end

-- Bar --------------------------------------------------------------------------------

--- Reads the look of the bar from the settings.
function Options.RefreshBarLayout()
    if not panel then return end
    panel.barStyle.Select(ns.db.barStyle)
    panel.layoutButtons.Select(ns.db.barLayout)
    panel.compactPlace.Select(ns.db.compactPlace)
    panel.orientationButtons.Select(ns.db.barOrientation)
    panel.rowSideButtons.Select(ns.db.barRowSide)
end

--- Selects the bar's "after placing" (totem row) choice.
function Options.RefreshBarVisibility()
    if not panel then return end
    panel.barVisibilityButtons.Select(ns.db.rowVisibility)
end

--- Page "Bar".
local function CreateBarPage(page)
    --- Applies a changed layout (out of combat).
    local function Relayout()
        ns.RebuildTotems()
        ns.Ring.ApplyPosition(ns.db)
        Options.RefreshLooks()
    end
    panel.barBanner = OtherView(page, "bar", L.BANNER_BAR, L.BANNER_USE_BAR)

    Head(page, L.SECTION_BEHAVIOR)
    Block(page, nil, function(b)
        local y
        panel.barShowButtons, y = InlineChoice(b, 0, L.OPTIONS_VISIBLE, {
            { "key", L.RING_SHOW_KEY, L.BAR_SHOW_KEY_DESC },
            { "hover", L.RING_SHOW_HOVER, L.BAR_SHOW_HOVER_DESC },
            { "always", L.RING_SHOW_ALWAYS, L.BAR_SHOW_ALWAYS_DESC },
        }, function(value)
            SetMove(false)
            ns.db.barAlwaysShow = value ~= "key"
            ns.db.barHover = value == "hover"
            ns.ApplyTheme()
            Options.RefreshRingShow()
        end, 160)
        panel.barKey = Text(b, 12, { 1, 0.85, 0.4 })
        panel.barKey:SetPoint("TOPLEFT", CHOICE_X + 4, y)
        y = y - 24
        -- what happens to the totem row
        panel.barVisibilityButtons, y = InlineChoice(b, y, L.OPTIONS_ROW_VISIBILITY, {
            { "close", L.OPTIONS_ROW_CLOSE, L.ROW_CLOSE_DESC },
            { "fade", L.OPTIONS_ROW_FADE, L.ROW_FADE_DESC },
            { "keep", L.OPTIONS_ROW_KEEP, L.ROW_KEEP_DESC },
        }, function(value)
            SetMove(false)
            ns.db.rowVisibility = value
            ns.ApplyTheme()
            Options.RefreshBarVisibility()
        end, 160)
        return y - BLOCK_GAP
    end)

    Head(page, L.SECTION_APPEARANCE)
    Block(page, nil, function(b)
        local y
        panel.barStyle, y = InlineChoice(b, 0, L.OPTIONS_STYLE, StyleSpecs(), function(value)
            SetMove(false)
            ns.db.barStyle = value
            Relayout()
        end, 96)
        panel.layoutButtons, y = InlineChoice(b, y, L.OPTIONS_BAR_LAYOUT, {
            { "rows", L.OPTIONS_BAR_LAYOUT_ROWS, L.BAR_LAYOUT_ROWS_DESC },
            { "pages", L.OPTIONS_BAR_LAYOUT_PAGES, L.BAR_LAYOUT_PAGES_DESC },
            { "compact", L.OPTIONS_BAR_LAYOUT_COMPACT, L.BAR_LAYOUT_COMPACT_DESC },
        }, function(value)
            SetMove(false)
            ns.db.barLayout = value
            ns.ApplyTheme()
            Relayout()
        end, 160)
        panel.barScale, y = InlineSlider(b, y, L.OPTIONS_SCALE, 50, 200, 5, "%d %%",
            function() return math.floor(ns.Settings.ClampBarScale(ns.db.barScale) * 100 + 0.5) end,
            function(v)
                SetMove(false)
                ns.db.barScale = ns.Settings.ClampBarScale(v / 100)
                if not ns.Ring.ApplyPosition(ns.db) then Notice(L.OPTIONS_COMBAT) end
            end)
        panel.barGap, y = InlineSlider(b, y, L.OPTIONS_BAR_GAP, ns.Settings.MIN_GAP, ns.Settings.MAX_GAP, 1, "%d px",
            function() return ns.Settings.ClampGap(ns.db.barGap) end,
            function(v)
                ns.db.barGap = ns.Settings.ClampGap(v)
                ns.RebuildTotems()
                if InCombatLockdown() then Notice(L.OPTIONS_COMBAT) end
            end)
        return y
    end)
    -- the open styles have neither names nor logo
    Block(page, function() return not ns.Looks.IsOpen(ns.db.barStyle) end, function(b)
        panel.barSetNames = RowOption(b, 0, L.OPTIONS_BAR_SET_NAMES, L.OPTIONS_BAR_SET_NAMES_DESC, function(on)
            ns.db.barSetNames = on
            ns.RebuildTotems() -- bar height changes with the names
            if InCombatLockdown() then Notice(L.OPTIONS_COMBAT) end
        end)
        panel.barLogo = RowOption(b, -ROW, L.OPTIONS_BAR_LOGO, L.OPTIONS_BAR_LOGO_DESC, function(on)
            if InCombatLockdown() then
                panel.barLogo:SetChecked(ns.db.barLogo ~= false)
                Notice(L.OPTIONS_COMBAT)
                return
            end
            ns.db.barLogo = on
            ns.RebuildTotems()
            ns.Ring.ApplyPosition(ns.db)
        end)
        return -2 * ROW
    end)
    Gap(page)

    local function Active() return ns.db.theme == "bar" end
    local function InRow() return ns.Looks.BarPlace(ns.db) == "row" end
    Head(page, L.OPTIONS_PLACE, function() return Active() or InRow() or ns.db.barLayout == "compact" end)
    Block(page, function() return ns.db.barLayout == "compact" end, function(b)
        local y
        panel.compactPlace, y = InlineChoice(b, 0, L.OPTIONS_WHERE, {
            { "row", L.PLACE_FREE, L.COMPACT_ROW_DESC },
            { "arc", L.COMPACT_ARC, L.COMPACT_ARC_DESC },
            { "player", L.PLACE_PLAYER, L.COMPACT_PLAYER_DESC },
        }, function(value)
            SetMove(false)
            ns.db.compactPlace = value
            ns.db.barDockOffset = { x = 0, y = 0 }
            Relayout()
        end, 160)
        return y
    end)
    Block(page, InRow, function(b)
        local y
        panel.orientationButtons, y = InlineChoice(b, 0, L.OPTIONS_BAR_ORIENTATION, {
            { "horizontal", L.OPTIONS_BAR_HORIZONTAL, L.BAR_HORIZONTAL_DESC },
            { "vertical", L.OPTIONS_BAR_VERTICAL, L.BAR_VERTICAL_DESC },
        }, function(value)
            SetMove(false)
            ns.db.barOrientation = value
            Relayout()
        end, 160)
        return y
    end)
    -- only a column has rows beside it, the one-row bar has none
    Block(page, function()
        return InRow() and ns.db.barOrientation == "vertical" and ns.db.barLayout ~= "pages"
    end, function(b)
        local y
        panel.rowSideButtons, y = InlineChoice(b, 0, L.OPTIONS_BAR_ROWS, {
            { "right", L.OPTIONS_BAR_RIGHT, L.BAR_RIGHT_DESC },
            { "left", L.OPTIONS_BAR_LEFT, L.BAR_LEFT_DESC },
        }, function(value)
            SetMove(false)
            ns.db.barRowSide = value
            Relayout()
        end, 160)
        return y
    end)
    Block(page, Active, function(b) return PositionLine(b, 0, "bar") end)
    Gap(page)

    panel.barUtility = Block(page, HasUtility, function(b)
        Section(b, COL1, 0, L.BAR_UTILITY, FULLW)
        return UTIL_TOP - 3 * UTIL_ROW
    end)
end

-- Window -------------------------------------------------------------------------

--- Side bar: page numbers in groups (the numbers stay, whatever the order).
local NAV = {
    { pages = { 1 } },
    { label = "NAV_DISPLAYS", pages = { 2, 3, 7, 8 }, states = true },
    { label = "NAV_TOTEMS", pages = { 4, 5 } },
    { label = "NAV_ADDON", pages = { 6, 9 } },
}

--- Entry of the side bar: name, on / off for displays, gold when chosen.
local function NavButton(index, label, y, hasState)
    local b = CreateFrame("Button", nil, panel)
    b:SetSize(SIDE - 22, 30)
    b:SetPoint("TOPLEFT", 14, y)
    b.glow = b:CreateTexture(nil, "BACKGROUND")
    b.glow:SetAllPoints()
    b.glow:SetColorTexture(0.30, 0.23, 0.11, 0.75)
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetPoint("TOPLEFT")
    b.mark:SetPoint("BOTTOMLEFT")
    b.mark:SetWidth(3)
    b.mark:SetColorTexture(unpack(GOLD))
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.06)
    b.text = Text(b, 14)
    b.text:SetPoint("LEFT", 12, 0)
    b.text:SetText(label)
    if hasState then
        b.state = Text(b, 11, MUTED)
        b.state:SetPoint("RIGHT", -8, 0)
    end
    b:SetScript("OnClick", function() Options.ShowPage(index) end)
    return b
end

--- Creates the window, the side bar and every page (on first open).
local function Create()
    Skin.Apply("night") -- the window always wears the night look; styles only dress ring and bar
    panel = CreateFrame("Frame", "TotemrufOptions", UIParent)
    panel:SetSize(SIDE + WIDTH + SCROLL_GUTTER, HEIGHT)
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
    Skin.Set(panel.bg, "SetTexture", "Panel")
    -- dark backing: the panel texture is slightly translucent, bright chat
    -- text behind the window must not shine through
    local backing = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
    backing:SetPoint("TOPLEFT", 10, -10)
    backing:SetPoint("BOTTOMRIGHT", -10, 10)
    Skin.Color(backing, { 0.03, 0.025, 0.02, 0.85 }, { 0.02, 0.03, 0.05, 0.9 })

    -- Side bar: crest and name, the pages in groups, "Move" at the bottom
    local side = panel:CreateTexture(nil, "BACKGROUND", nil, 1)
    side:SetPoint("TOPLEFT", 14, -14)
    side:SetPoint("BOTTOMLEFT", 14, 14)
    side:SetWidth(SIDE - 14)
    side:SetColorTexture(0.01, 0.015, 0.025, 0.55)
    local edge = panel:CreateTexture(nil, "ARTWORK")
    edge:SetWidth(1)
    edge:SetPoint("TOPLEFT", SIDE, -14)
    edge:SetPoint("BOTTOMLEFT", SIDE, 14)
    edge:SetColorTexture(0.16, 0.19, 0.26, 1)
    local logo = panel:CreateTexture(nil, "ARTWORK")
    logo:SetSize(64, 64)
    logo:SetPoint("TOP", panel, "TOPLEFT", SIDE / 2 + 4, -16)
    logo:SetTexture(MEDIA .. "Logo-Crest")
    local titleText = Heading(panel, 18)
    titleText:SetPoint("TOP", logo, "BOTTOM", 0, -4)
    titleText:SetText("Totemruf")

    local close = CreateFrame("Button", nil, panel)
    close:SetSize(28, 28)
    close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, -24)
    close.text = Text(close, 18, MUTED, "Fonts\\ARIALN.TTF")
    close.text:SetPoint("CENTER", 0, 1)
    close.text:SetText("x")
    close:SetScript("OnEnter", function() close.text:SetTextColor(unpack(GOLD)) end)
    close:SetScript("OnLeave", function() close.text:SetTextColor(unpack(MUTED)) end)
    close:SetScript("OnClick", function() panel:Hide() end)
    panel.close = close

    -- pages: name in the side bar, title, one sentence about it
    local pages = {
        { L.TAB_START, L.TAB_START, L.INTRO_START },
        { L.TAB_RING, L.TAB_RING, L.INTRO_RING },
        { L.TAB_BAR, L.TAB_BAR, L.INTRO_BAR },
        { L.TAB_SETS, L.TAB_SETS, L.INTRO_SETS },
        { L.TAB_KEYS, L.TAB_KEYS, L.INTRO_KEYS },
        { L.TAB_PROFILES, L.TAB_PROFILES, L.INTRO_PROFILES },
        { L.TAB_SHOCKS, L.SECTION_SHOCKS, L.INTRO_SHOCKS },
        { L.TAB_MAELSTROM, L.SECTION_MAELSTROM, L.INTRO_MAELSTROM },
        { L.TAB_GENERAL, L.TAB_GENERAL, L.INTRO_GENERAL },
    }
    panel.info = pages
    panel.tabs, panel.resetButtons = {}, {}
    local y = -116
    for _, group in ipairs(NAV) do
        if group.label then
            local t = Text(panel, 11, MUTED)
            t:SetPoint("TOPLEFT", 18, y - 8)
            t:SetText(L[group.label])
            y = y - 26
        end
        for _, index in ipairs(group.pages) do
            panel.tabs[index] = NavButton(index, pages[index][1], y, group.states)
            y = y - 31
        end
    end
    panel.move = ChoiceButton(panel, SIDE - 26, 32, L.COMBAT_MOVE, function() SetMove(not panel.moving) end, 13)
    panel.move:SetPoint("BOTTOMLEFT", 16, 18)
    Explain(panel.move, L.COMBAT_MOVE_DESC)

    -- above the page: title and intro; below it: the help line
    panel.title = Heading(panel, 22)
    panel.title:SetPoint("TOPLEFT", SIDE + 30, -20)
    panel.intro = Text(panel, 12, MUTED)
    panel.intro:SetPoint("TOPLEFT", SIDE + 30, -52)
    panel.intro:SetWidth(WIDTH - 60)
    panel.intro:SetJustifyH("LEFT")
    for _, rule in ipairs({ { "TOPLEFT", "TOPRIGHT", -TOP + 8 }, { "BOTTOMLEFT", "BOTTOMRIGHT", FOOT - 4 } }) do
        local line = panel:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint(rule[1], SIDE + 22, rule[3])
        line:SetPoint(rule[2], -24, rule[3])
        line:SetColorTexture(0.16, 0.19, 0.26, 1)
    end
    panel.help = Text(panel, 12, MUTED)
    panel.notice = Text(panel, 12, { 1, 0.4, 0.3 })
    for _, t in ipairs({ panel.help, panel.notice }) do
        t:SetPoint("LEFT", panel, "BOTTOMLEFT", SIDE + 30, FOOT / 2 + 3)
        t:SetWidth(WIDTH - 50)
        t:SetJustifyH("LEFT")
    end

    -- Pages: each lives in a scroll frame; a slim scroll bar appears as soon
    -- as a page is taller than the window (page:SetHeight).
    panel.pages = {}
    for i = 1, #pages do
        -- the page keeps its coordinates and starts scrolled by TOP_SKIP
        local scroll = CreateFrame("ScrollFrame", nil, panel)
        scroll:SetPoint("TOPLEFT", SIDE, -TOP)
        scroll:SetPoint("BOTTOMRIGHT", -SCROLL_GUTTER, FOOT)
        -- clip buttons and check boxes too (not only textures and texts)
        if scroll.SetClipsChildren then scroll:SetClipsChildren(true) end
        local page = CreateFrame("Frame", nil, scroll)
        page.minHeight = HEIGHT - TOP - FOOT + TOP_SKIP
        page:SetSize(WIDTH, page.minHeight)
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
        Skin.Color(rail, { 0.47, 0.36, 0.20, 1 }, { 0.18, 0.22, 0.30, 1 })
        for _, point in ipairs({ "TOP", "BOTTOM" }) do
            local cap = bar:CreateTexture(nil, "BORDER")
            cap:SetSize(12, 12)
            cap:SetPoint("CENTER", bar, point, 0, 0)
            Skin.Set(cap, "SetTexture", "ScrollCap")
        end
        local thumb = bar:CreateTexture(nil, "ARTWORK")
        Skin.Set(thumb, "SetTexture", "ScrollThumb")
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
    panel.ringUtilityRows, panel.barUtilityRows = {}, {}
    CreateStartPage(panel.pages[1])
    CreateRingPage(panel.pages[2])
    CreateBarPage(panel.pages[3])
    ns.OptionsSets.CreateSetsPage(panel.pages[4])
    ns.OptionsSets.CreateKeysPage(panel.pages[5])
    ns.OptionsProfiles.CreatePage(panel.pages[6])
    CreateShockPage(panel.pages[7])
    CreateMaelstromPage(panel.pages[8])
    CreateGeneralPage(panel.pages[9])
    panel.ready = true

    panel:SetScale(ns.Settings.ClampOptionsScale(ns.db.optionsScale))
    Options.ApplyFont()

    -- the fight is about to begin: last chance to end the move mode
    panel:RegisterEvent("PLAYER_REGEN_DISABLED")
    panel:SetScript("OnEvent", function() SetMove(false) end)
    panel:SetScript("OnHide", function()
        SetMove(false)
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
    panel.ringScale.Refresh()
    Options.RefreshMode()
    panel.timers:SetChecked(ns.db.showTimers)
    Options.RefreshCombat()
    panel.ranks:SetChecked(ns.db.showRanks)
    panel.tooltips:SetChecked(ns.db.showTooltips)
    panel.effect:SetChecked(ns.db.callEffect)
    panel.elementIcons.Select(ns.db.elementIcons or "auto")
    panel.minimap:SetChecked(ns.db.minimap.show)
    panel.hideBar:SetChecked(ns.db.hideBlizzardTotemBar)
    panel.rangeGray:SetChecked(ns.db.rangeGray ~= false)
    Options.RefreshRingShow()
    Options.RefreshAfterCast()
    panel.ringStyle.Select(ns.db.style)
    Options.RefreshBarVisibility()
    panel.barScale.Refresh()
    panel.barGap.Refresh()
    Options.RefreshBarLayout()
    panel.barSetNames:SetChecked(ns.db.barSetNames)
    panel.barLogo:SetChecked(ns.db.barLogo ~= false)
    panel.windowScale.Refresh()
    panel.fontButtons.Select(ns.db.optionsFont)
    panel.languageButtons.Select(ns.db.language or "auto")
    SetMove(false, true)
    Options.RefreshUtility()
    Options.ShowPage(panel.page or 1)
end

-- Scroll bar of a page: only when the page is taller than the visible area.
function Options.UpdateScroll(page)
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

--- Shows page `index` and refreshes its content.
---@param index integer
function Options.ShowPage(index)
    panel.page = index
    for i, page in ipairs(panel.pages) do
        page.scroll:SetShown(i == index)
        page:SetShown(i == index)
        Options.UpdateScroll(page)
    end
    for i, tab in ipairs(panel.tabs) do
        tab.glow:SetShown(i == index)
        tab.mark:SetShown(i == index)
        tab.text:SetTextColor(unpack(i == index and GOLD or TEXT))
    end
    panel.title:SetText(panel.info[index][2])
    panel.intro:SetText(panel.info[index][3])
    if index ~= 2 and panel.utilityPreview then
        panel.utilityPreview = nil
        ns.Ring.SetPreview(nil)
    end
    Notice("")
    Help(nil)
    if index == 1 then Options.RefreshReady() end
    if index == 4 then ns.OptionsSets.RefreshSets() end
    if index == 5 then ns.OptionsSets.RefreshKeys() end
    if index == 6 then ns.OptionsProfiles.Refresh() end
end

-- Shared helpers for the other option pages (Client/OptionsSets.lua).
Options.Text, Options.PlateButton, Options.Notice = Text, PlateButton, Notice
Options.ChoiceButton, Options.Section, Options.WIDTH, Options.MUTED = ChoiceButton, Section, WIDTH, MUTED
Options.CheckBox, Options.Option, Options.Heading = CheckBox, Option, Heading
Options.TEXT, Options.GOLD = TEXT, GOLD

--- Opens or closes the settings window.
function Options.Toggle()
    if not panel then Create() end
    panel:SetShown(not panel:IsShown())
end
