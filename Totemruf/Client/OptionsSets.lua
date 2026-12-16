-- Client/OptionsSets.lua
-- Two pages of the settings window:
--   "Sets"          set list (left) and set editor (right): icon, name,
--                   totems, behavior, "active in"; automatic switching.
--   "Keys"          every Totemruf binding in one place, with key capture.
--
-- Key capture listens to the keyboard only while a field waits for a key, so
-- movement keys are never blocked. Totemruf never assigns keys on its own.
local _, ns = ...

local OptionsSets = {}
ns.OptionsSets = OptionsSets

local L = ns.L
local MEDIA = ns.Themes.MEDIA
local Skin = ns.Skin
-- Selected state: gold plate for plate buttons, gold outline for list entries
-- and fields (hover: the same outline, fainter).

local setsPage, keysPage
local selected = 1
local listButtons, slotButtons, dropdown = {}, {}, nil
local keyRows = {}

-- Shortcuts to the shared window helpers (Client/Options.lua).
local function Text(...) return ns.Options.Text(...) end
local function PlateButton(...) return ns.Options.PlateButton(...) end
local function Notice(msg) ns.Options.Notice(msg) end

--- Sets of the active profile.
local function Sets() return ns.charDB.sets end

--- Gold selection glow: "plate" for plate buttons, "list" for list entries.
local function SelectGlow(button, kind)
    local g = button:CreateTexture(nil, "ARTWORK", nil, 1)
    Skin.Set(g, "SetTexture", kind == "plate" and "PlateSelected" or "ListSelected")
    g:SetAllPoints()
    g:Hide()
    button.glow = g
    return g
end

-- Background with a thin border: the border lies BEHIND the background and
-- only shows as a 1 px edge.
local function Field(frame, r, g, b, a, br, bg, bb)
    local border = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    Skin.Color(border, { br, bg, bb, 1 }, { 0.30, 0.27, 0.24, 1 })
    local back = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    back:SetAllPoints()
    Skin.Color(back, { r, g, b, a }, { 0.035, 0.05, 0.085, a })
end

--- Faint gold outline while the mouse is over a button.
local function Hover(button)
    Skin.Set(button, "SetHighlightTexture", "ListSelected")
    button:GetHighlightTexture():SetAlpha(0.45)
end

--- Round spell icon in a bronze ring.
---@return table icon
---@return table ring
local function RoundIcon(parent, size)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size * 0.76, size * 0.76)
    ns.RoundIcon(icon)
    local ring = parent:CreateTexture(nil, "OVERLAY")
    ring:SetSize(size, size)
    Skin.Set(ring, "SetTexture", "IconRing")
    ring:SetPoint("CENTER", icon, "CENTER")
    return icon, ring
end

-- Applies changed sets: secure attributes, bindings names, pages.
local function Apply()
    ns.RebuildTotems()
    if InCombatLockdown() then Notice(L.OPTIONS_COMBAT) end
    OptionsSets.RefreshSets()
    OptionsSets.RefreshKeys()
end

-- Key capture (shared by both pages) ---------------------------------------

local capture -- { button, action, slot }

--- Readable text of a binding key.
local function KeyText(key)
    if not key then return L.KEYS_UNBOUND end
    return GetBindingText and GetBindingText(key) or key
end

--- Pressed modifier prefix ("SHIFT-", "CTRL-", "ALT-").
local function Modifiers()
    return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
end

--- Ends key capture: binds `key` (nil = cancel) and saves the bindings.
local function FinishCapture(key)
    local c = capture
    capture = nil
    if not c then return end
    -- give the keyboard back to the game (an OnKeyDown script alone would
    -- keep the frame catching every key, e.g. W/A/S/D)
    c.button:SetScript("OnKeyDown", nil)
    c.button:EnableKeyboard(false)
    if key and not InCombatLockdown() then
        local keys = { GetBindingKey(c.action) }
        if keys[c.slot] then SetBinding(keys[c.slot]) end
        local existing = GetBindingAction(key)
        if existing and existing ~= "" and existing ~= c.action then
            local name = _G["BINDING_NAME_" .. existing] or existing
            Notice(L.KEYS_REPLACED:format(KeyText(key), name))
        end
        SetBinding(key, c.action)
        ns.SaveTotemrufBindings()
    end
    OptionsSets.RefreshKeys()
    OptionsSets.RefreshSets()
end

local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

-- Key handler of the field that waits for a key (set only while capturing).
local function CaptureKeyDown(self, key)
    if not capture or capture.button ~= self then return end
    if key == "ESCAPE" then
        FinishCapture(nil)
    elseif not key:find("SHIFT") and not key:find("CTRL") and not key:find("ALT") then
        FinishCapture(Modifiers() .. key)
    end
end

-- A field that shows the key of `action` (slot 1 or 2) and captures a new one.
local function KeyField(parent, width)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 28)
    Field(b, 0.07, 0.06, 0.05, 1, 0.55, 0.45, 0.30)
    Hover(b)
    b.text = Text(b, 13, ns.Options.TEXT)
    b.text:SetPoint("CENTER")
    b.text:SetWidth(width - 8)
    b.text:SetWordWrap(false)
    SelectGlow(b, "list")
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(self, mouse)
        if capture and capture.button == self then
            if MOUSE_KEYS[mouse] then FinishCapture(Modifiers() .. MOUSE_KEYS[mouse]) end
            return
        end
        if InCombatLockdown() then
            Notice(L.OPTIONS_COMBAT)
            return
        end
        if capture then FinishCapture(nil) end
        if not self.action then return end
        capture = { button = self, action = self.action, slot = self.slot or 1 }
        self.text:SetText(L.KEYS_PRESS)
        self.glow:Show()
        -- Only the field that waits for a key takes the keyboard, and only
        -- until the key arrives (see FinishCapture).
        self:SetScript("OnKeyDown", CaptureKeyDown)
        self:EnableKeyboard(true)
        if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
    end)
    b:SetScript("OnHide", function(self) if capture and capture.button == self then FinishCapture(nil) end end)
    return b
end

--- Shows the key of binding `action` (slot 1 or 2) in a key field.
local function SetKeyField(field, action, slot)
    field.action, field.slot = action, slot
    local keys = { GetBindingKey(action) }
    field.text:SetText(KeyText(keys[slot]))
    field.glow:Hide()
end

--- Removes both keys of a binding.
local function ClearAction(action)
    if InCombatLockdown() then
        Notice(L.OPTIONS_COMBAT)
        return
    end
    for _, key in ipairs({ GetBindingKey(action) }) do SetBinding(key) end
    ns.SaveTotemrufBindings()
    OptionsSets.RefreshKeys()
    OptionsSets.RefreshSets()
end

-- Sets page -------------------------------------------------------------------

local ROW_STEP, ROW_HEIGHT = 32, 30
local EDITOR_WIDTH = 418
local ARROW_UP = "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up"
local ARROW_DOWN = "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up"
local REMOVE = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"

--- Closes the totem dropdown of the set editor.
local function CloseDropdown()
    if dropdown then dropdown:Hide() end
end

-- Choices of one element: every totem and (with "show all ranks") each
-- learned lower rank.
local function TotemChoices(elementKey)
    local choices = {}
    for _, slot in ipairs((ns.catalogByElement or {})[elementKey] or {}) do
        choices[#choices + 1] = { label = slot.name, icon = slot.icon, key = slot.key, locked = slot.status ~= "ready" }
        if ns.db.showRanks and slot.status == "ready" then
            for _, r in ipairs(slot.ranks or {}) do
                local rank = r.spell:match("%((.-)%)$")
                choices[#choices + 1] = { label = slot.name .. " (" .. L.RANK .. " " .. r.label .. ")",
                    icon = slot.icon, key = slot.key, rank = rank }
            end
        end
    end
    return choices
end

--- Tooltip with title and explanation on hover.
local function Tip(button, title, text)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(title)
        if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

--- Small icon button (move up/down, remove).
local function IconButton(parent, size, texture, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b:SetNormalTexture(texture)
    b:SetHighlightTexture(texture, "ADD")
    b:SetScript("OnClick", onClick)
    return b
end

-- Dropdown: element filter on top, totems of that element below. `index`
-- is the list position to replace, nil adds a new totem.
local function ShowChoices(index, elementKey, anchor)
    local set = Sets()[selected]
    if not set then return end
    if not dropdown then
        dropdown = CreateFrame("Frame", nil, TotemrufOptions or setsPage)
        dropdown:SetFrameStrata("DIALOG")
        dropdown:EnableMouse(true)
        Field(dropdown, 0.06, 0.05, 0.04, 0.98, 0.85, 0.68, 0.35)
        dropdown.entries, dropdown.filters = {}, {}
        for k, element in ipairs(ns.Elements.list) do
            local f = CreateFrame("Button", nil, dropdown)
            f:SetSize(52, 30)
            f:SetPoint("TOPLEFT", 6 + (k - 1) * 63, -6)
            f.symbol = f:CreateTexture(nil, "ARTWORK")
            f.symbol:SetSize(26, 26)
            f.symbol:SetPoint("CENTER")
            f.symbol:SetTexture(MEDIA .. "Symbol-" .. element.key)
            -- every filter has a frame in its element color; the chosen one is gold
            f.frame = f:CreateTexture(nil, "BORDER")
            f.frame:SetAllPoints()
            Skin.Set(f.frame, "SetTexture", "ListSelected")
            f.frame:SetVertexColor(element.glow[1], element.glow[2], element.glow[3], 1)
            f.frame:SetAlpha(0.55)
            SelectGlow(f, "list")
            Hover(f)
            Tip(f, L[element.labelKey])
            f.elementKey = element.key
            dropdown.filters[k] = f
        end
    end
    dropdown.index, dropdown.anchor = index, anchor
    for _, f in ipairs(dropdown.filters) do
        f.glow:SetShown(f.elementKey == elementKey)
        f:SetScript("OnClick", function() ShowChoices(index, f.elementKey, anchor) end)
    end

    local choices = TotemChoices(elementKey)
    local maxRows = 14
    for i, choice in ipairs(choices) do
        if i > maxRows then break end
        local e = dropdown.entries[i]
        if not e then
            e = CreateFrame("Button", nil, dropdown)
            e:SetSize(250, 24)
            e:SetPoint("TOPLEFT", 6, -42 - (i - 1) * 25)
            Hover(e)
            e.icon = e:CreateTexture(nil, "ARTWORK")
            e.icon:SetSize(20, 20)
            e.icon:SetPoint("LEFT", 2, 0)
            ns.RoundIcon(e.icon)
            e.text = Text(e, 13)
            e.text:SetPoint("LEFT", 28, 0)
            e.text:SetJustifyH("LEFT")
            e.text:SetWidth(218)
            e.text:SetWordWrap(false)
            dropdown.entries[i] = e
        end
        e.icon:SetTexture(choice.icon)
        e.icon:SetDesaturated(choice.locked and true or false)
        e.text:SetText(choice.label)
        if choice.locked then e.text:SetTextColor(0.6, 0.6, 0.6) else e.text:SetTextColor(unpack(ns.Options.TEXT)) end
        e:SetScript("OnClick", function()
            if index and set.list[index] then
                set.list[index].key, set.list[index].rank = choice.key, choice.rank
                ns.Sets.FixCallMarks(set.list, ns.Catalog, true)
            else
                ns.Sets.AddTotem(set, choice.key, choice.rank, ns.Catalog)
            end
            CloseDropdown()
            Apply()
        end)
        e:Show()
    end
    local shown = math.min(#choices, maxRows)
    for i = shown + 1, #dropdown.entries do dropdown.entries[i]:Hide() end
    dropdown:SetSize(262, 48 + shown * 25)
    dropdown:ClearAllPoints()
    dropdown:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 30, -2)
    dropdown:Show()
end

--- Entry `i` of the set list (icon, name, totems, star).
local function ListButton(i)
    local b = listButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, setsPage)
    b:SetSize(214, 46)
    b:SetPoint("TOPLEFT", 22, -66 - (i - 1) * 50)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    Skin.Color(bg, { 0.09, 0.08, 0.06, 0.9 }, { 0.07, 0.09, 0.14, 0.92 })
    Hover(b)
    b.setIcon = b:CreateTexture(nil, "ARTWORK")
    b.setIcon:SetSize(34, 34)
    b.setIcon:SetPoint("LEFT", 6, 0)
    b.setIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.name = Text(b, 14)
    b.name:SetPoint("TOPLEFT", 46, -6)
    b.name:SetWidth(104)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.key = Text(b, 11, ns.Options.MUTED)
    b.key:SetPoint("TOPRIGHT", -30, -7)
    -- star: the active set (key "active set"); click to make this one active
    b.star = CreateFrame("Button", nil, b)
    b.star:SetSize(20, 20)
    b.star:SetPoint("TOPRIGHT", -6, -4)
    b.star.icon = b.star:CreateTexture(nil, "ARTWORK")
    b.star.icon:SetAllPoints()
    b.star.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
    b.star:SetScript("OnClick", function()
        if InCombatLockdown() then
            Notice(L.OPTIONS_COMBAT)
            return
        end
        ns.SetActiveSet(ns.charDB.activeSet == i and 0 or i)
        OptionsSets.RefreshSets()
    end)
    Tip(b.star, L.SETS_ACTIVE, L.SETS_ACTIVE_DESC)
    b.minis = {}
    for k = 1, ns.Sets.MAX_TOTEMS do
        local icon, ring = RoundIcon(b, 18)
        icon:SetPoint("BOTTOMLEFT", 46 + (k - 1) * 20, 6)
        b.minis[k] = { icon = icon, ring = ring }
    end
    SelectGlow(b, "list")
    b:SetScript("OnClick", function()
        selected = i
        CloseDropdown()
        ns.IconPicker.Close()
        OptionsSets.RefreshSets()
    end)
    listButtons[i] = b
    return b
end

-- One editor row per totem of the set.
local function TotemRow(editor, k)
    local b = slotButtons[k]
    if b then return b end
    b = CreateFrame("Button", nil, editor)
    b:SetSize(EDITOR_WIDTH, ROW_HEIGHT)
    b:SetPoint("TOPLEFT", 0, -36 - (k - 1) * ROW_STEP)
    b.slotRow = true
    Field(b, 0.08, 0.07, 0.05, 0.95, 0.40, 0.31, 0.18)
    Hover(b)
    b.symbol = b:CreateTexture(nil, "ARTWORK")
    b.symbol:SetSize(20, 20)
    b.symbol:SetPoint("LEFT", 5, 0)
    b.icon, b.ring = RoundIcon(b, 28)
    b.icon:SetPoint("LEFT", 34, 0)
    b.totem = Text(b, 13)
    b.totem:SetPoint("LEFT", b.icon, "RIGHT", 9, 0)
    b.totem:SetWidth(240)
    b.totem:SetJustifyH("LEFT")
    b.totem:SetWordWrap(false)
    b:SetScript("OnClick", function(self)
        local set = Sets()[selected]
        local entry = set and set.list[k]
        local totem = entry and ns.Catalog.GetTotem(entry.key)
        ShowChoices(k, totem and totem.element or "earth", self)
    end)

    b.call = CreateFrame("CheckButton", nil, b)
    b.call:SetSize(22, 22)
    b.call:SetPoint("LEFT", 296, 0)
    Skin.Set(b.call, "SetNormalTexture", "CheckBox")
    Skin.Set(b.call, "SetCheckedTexture", "CheckMarkThin")
    b.call:SetScript("OnClick", function(self)
        local set = Sets()[selected]
        if set then
            ns.Sets.SetCallMark(set.list, k, self:GetChecked() and true or false, ns.Catalog)
            Apply()
        end
    end)
    Tip(b.call, L.SETS_CALL_MARK, L.SETS_CALL_MARK_DESC)

    b.up = IconButton(b, 20, ARROW_UP, function()
        local set = Sets()[selected]
        if set and ns.Sets.MoveTotem(set, k, -1) then Apply() end
    end)
    b.up:SetPoint("LEFT", 330, 0)
    Tip(b.up, L.SETS_MOVE_UP)
    b.down = IconButton(b, 20, ARROW_DOWN, function()
        local set = Sets()[selected]
        if set and ns.Sets.MoveTotem(set, k, 1) then Apply() end
    end)
    b.down:SetPoint("LEFT", 354, 0)
    Tip(b.down, L.SETS_MOVE_DOWN)
    b.remove = IconButton(b, 20, REMOVE, function()
        local set = Sets()[selected]
        if set then
            ns.Sets.RemoveTotem(set, k, ns.Catalog)
            CloseDropdown()
            Apply()
        end
    end)
    b.remove:SetPoint("LEFT", 388, 0)
    Tip(b.remove, L.SETS_REMOVE_TOTEM)
    slotButtons[k] = b
    return b
end

--- Tab "Sets".
function OptionsSets.CreateSetsPage(page)
    setsPage = page

    page.empty = Text(page, 14, ns.Options.MUTED)
    page.empty:SetPoint("TOPLEFT", 30, -76)
    page.empty:SetText(L.SETS_EMPTY_LIST)

    page.new = PlateButton(page, 214, 38, L.SETS_NEW, function()
        local index = ns.Sets.Add(Sets())
        if index then
            selected = index
            Apply()
        end
    end)
    page.new:SetPoint("TOPLEFT", 22, -372)

    -- Editor
    local editor = CreateFrame("Frame", nil, page)
    editor:SetPoint("TOPLEFT", 262, -62)
    editor:SetSize(EDITOR_WIDTH, 500)
    page.editor = editor

    -- set icon: click opens the icon picker
    local iconButton = CreateFrame("Button", nil, editor)
    iconButton:SetSize(30, 30)
    iconButton:SetPoint("TOPLEFT", 2, 0)
    Field(iconButton, 0.05, 0.04, 0.03, 1, 0.85, 0.66, 0.30)
    iconButton.icon = iconButton:CreateTexture(nil, "ARTWORK")
    iconButton.icon:SetPoint("TOPLEFT", 1, -1)
    iconButton.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    iconButton.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    Hover(iconButton)
    Tip(iconButton, L.ICON_PICK, L.ICON_BUTTON_DESC)
    iconButton:SetScript("OnClick", function(self)
        local set = Sets()[selected]
        if not set then return end
        if ns.IconPicker.IsShown() then
            ns.IconPicker.Close()
            return
        end
        local index = selected
        local resolved = ns.Ring.GetSets()[index]
        ns.IconPicker.Open(self, set.icon, ns.Sets.Icon(nil, resolved and resolved.slots), function(icon)
            local target = Sets()[index]
            if not target then return end
            target.icon = icon
            Apply()
        end)
    end)
    editor.iconButton = iconButton

    local nameLabel = Text(editor, 15)
    nameLabel:SetPoint("TOPLEFT", 44, -8)
    nameLabel:SetText(L.SETS_NAME)
    local box = CreateFrame("EditBox", nil, editor)
    box:SetSize(180, 26)
    box:SetPoint("TOPLEFT", 96, -2)
    box:SetAutoFocus(false)
    box:SetMaxLetters(20)
    box:SetFontObject(ChatFontNormal)
    box:SetTextInsets(6, 6, 0, 0)
    Field(box, 0.05, 0.04, 0.03, 1, 0.65, 0.50, 0.25)
    local function SaveName(self)
        local set = Sets()[selected]
        local text = self:GetText():gsub("^%s+", ""):gsub("%s+$", "")
        if set and text ~= "" and text ~= set.name then
            set.name = text
            Apply()
        end
        self:ClearFocus()
    end
    box:SetScript("OnEnterPressed", SaveName)
    box:SetScript("OnEditFocusLost", SaveName)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    editor.name = box

    for k = 1, ns.Sets.MAX_TOTEMS do TotemRow(editor, k):Hide() end
    editor.add = PlateButton(editor, 180, 28, L.SETS_ADD_TOTEM, function(self)
        ShowChoices(nil, "earth", self)
    end)
    editor.add.text:SetFont("Fonts\\FRIZQT__.TTF", 13, "")

    -- lower block (behavior, active in) follows the totem list (RefreshSets)
    local lower = CreateFrame("Frame", nil, editor)
    lower:SetSize(EDITOR_WIDTH, 220)
    lower:SetPoint("TOPLEFT", 0, -306)
    editor.lower = lower
    ns.Options.Section(lower, -10, 0, L.SETS_BEHAVIOR_TITLE, EDITOR_WIDTH + 14)
    editor.behaviors = {}
    local behaviorSpecs = {
        -- name, full explanation (tooltip), short explanation (below the buttons)
        { "ring", L.SETS_RING, L.SETS_RING_DESC, L.SETS_RING_SHORT },
        { "sequence", L.SETS_SEQUENCE, L.SETS_SEQUENCE_DESC, L.SETS_SEQUENCE_SHORT },
        { "call", L.SETS_CALL, L.SETS_CALL_DESC, L.SETS_CALL_SHORT },
    }
    for i, spec in ipairs(behaviorSpecs) do
        local b = PlateButton(lower, 138, 32, spec[2], function()
            local set = Sets()[selected]
            if set then
                set.behavior = spec[1]
                Apply()
            end
        end)
        b:SetPoint("TOPLEFT", (i - 1) * 140, -40)
        b.text:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
        b.behavior, b.description = spec[1], spec[4]
        SelectGlow(b, "plate")
        Tip(b, spec[2], spec[3])
        editor.behaviors[i] = b
    end
    -- What the chosen behavior does, in one to three lines.
    editor.behaviorText = Text(lower, 12, ns.Options.MUTED)
    -- own block for the explanation (up to three lines)
    editor.behaviorText:SetPoint("TOPLEFT", 6, -78)
    editor.behaviorText:SetWidth(EDITOR_WIDTH - 12)
    editor.behaviorText:SetJustifyH("LEFT")

    -- (keys of single sets live in the tab Keys -> Advanced)
    editor.delete = PlateButton(editor, 140, 32, L.SETS_DELETE, function()
        local active = ns.charDB.activeSet
        if active == selected then
            ns.charDB.activeSet = 0
        elseif active > selected then
            ns.charDB.activeSet = active - 1
        end
        ns.Sets.Remove(Sets(), selected)
        selected = math.max(1, selected - 1)
        CloseDropdown()
        Apply()
    end)
    editor.delete:SetSize(126, 28)
    editor.delete:SetPoint("TOPLEFT", EDITOR_WIDTH - 126, -1)
    editor.delete.text:SetFont("Fonts\\FRIZQT__.TTF", 12, "")

    -- automatically active in these situations
    ns.Options.Section(lower, -10, -146, L.SETS_AUTO_TITLE, EDITOR_WIDTH + 14)
    editor.auto = {}
    local situationLabels = { world = L.SIT_WORLD, dungeon = L.SIT_DUNGEON, raid = L.SIT_RAID, pvp = L.SIT_PVP }
    local x = 4
    for _, situation in ipairs(ns.Sets.SITUATIONS) do
        local c = CreateFrame("CheckButton", nil, lower)
        c:SetSize(22, 22)
        c:SetPoint("TOPLEFT", x, -188)
        Skin.Set(c, "SetNormalTexture", "CheckBox")
        Skin.Set(c, "SetCheckedTexture", "CheckMarkThin")
        c:SetScript("OnClick", function(self)
            local set = Sets()[selected]
            if set then
                local previous = ns.Sets.SetAuto(Sets(), selected, situation, self:GetChecked() and true or false)
                if previous then
                    Notice(L.MSG_AUTO_MOVED:format(situationLabels[situation], set.name, Sets()[previous].name))
                end
                ns.ApplySituation(true)
                OptionsSets.RefreshSets()
            end
        end)
        Tip(c, L.SETS_AUTO .. " " .. situationLabels[situation], L.SETS_AUTO_DESC)
        local t = Text(lower, 12)
        t:SetPoint("LEFT", c, "RIGHT", 2, 0)
        t:SetText(situationLabels[situation])
        c.situation = situation
        editor.auto[#editor.auto + 1] = c
        x = x + 104
    end

    -- global: switch the active set automatically (manual choice always works)
    page.autoSwitch = CreateFrame("CheckButton", nil, page)
    page.autoSwitch:SetSize(24, 24)
    page.autoSwitch:SetPoint("TOPLEFT", 24, -436)
    Skin.Set(page.autoSwitch, "SetNormalTexture", "CheckBox")
    Skin.Set(page.autoSwitch, "SetCheckedTexture", "CheckMarkThin")
    page.autoSwitch:SetScript("OnClick", function(self)
        ns.charDB.autoSwitch = self:GetChecked() and true or false
        if ns.charDB.autoSwitch then ns.ApplySituation(true) end
        OptionsSets.RefreshSets()
    end)
    Tip(page.autoSwitch, L.SETS_AUTO_SWITCH, L.SETS_AUTO_SWITCH_DESC)

    -- "in sequence": pause after which it starts over at the first totem
    -- (shown below the behavior buttons while "in sequence" is chosen)
    local resetRow = CreateFrame("Frame", nil, editor.lower)
    resetRow:SetPoint("TOPLEFT", 0, -112)
    resetRow:SetSize(EDITOR_WIDTH, 22)
    editor.resetRow = resetRow
    local resetLabel = Text(resetRow, 13)
    resetLabel:SetPoint("LEFT", 6, 0)
    resetLabel:SetText(L.SETS_RESET_SHORT)
    local slider = CreateFrame("Slider", nil, resetRow)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(150, 14)
    slider:SetPoint("LEFT", 180, 0)
    -- the value sits right of the slider, so a long label never covers it
    page.resetValue = Text(resetRow, 13, { 1, 0.85, 0.4 })
    page.resetValue:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    slider:SetMinMaxValues(0, ns.Sets.SEQUENCE_RESET_MAX)
    slider:SetValueStep(5)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    Skin.Set(track, "SetTexture", "SliderTrack")
    Skin.Set(slider, "SetThumbTexture", "SliderThumb")
    slider:GetThumbTexture():SetSize(20, 20)
    slider:SetScript("OnValueChanged", function(_, value)
        local seconds = ns.Sets.ClampReset(math.floor(value / 5 + 0.5) * 5)
        if seconds == ns.db.sequenceReset then return end
        ns.db.sequenceReset = seconds
        OptionsSets.RefreshReset()
        ns.RebuildTotems()
        if InCombatLockdown() then Notice(L.OPTIONS_COMBAT) end
    end)
    Tip(slider, L.SETS_RESET, L.SETS_RESET_DESC)
    page.resetSlider = slider
    local autoText = Text(page, 13)
    autoText:SetPoint("LEFT", page.autoSwitch, "RIGHT", 6, 0)
    autoText:SetText(L.SETS_AUTO_SWITCH)
    local autoNote = Text(page, 11, ns.Options.MUTED)
    autoNote:SetPoint("TOPLEFT", autoText, "BOTTOMLEFT", 0, -4)
    autoNote:SetWidth(200)
    autoNote:SetJustifyH("LEFT")
    autoNote:SetText(L.SETS_AUTO_SWITCH_NOTE)

    local hint = Text(page, 11, ns.Options.MUTED)
    hint:SetPoint("BOTTOM", 0, 14)
    hint:SetWidth(660)
    hint:SetText(L.SETS_HINT)
    page.hint = hint
    page.baseHeight = page:GetHeight()

    page:SetScript("OnHide", function()
        CloseDropdown()
        ns.IconPicker.Close() -- lives on the window, not on the page
    end)
end

--- Value of the "start over after" slider of "in sequence".
function OptionsSets.RefreshReset()
    if not setsPage then return end
    local seconds = ns.db.sequenceReset
    setsPage.resetValue:SetText(seconds > 0 and (seconds .. " s") or L.SETS_RESET_COMBAT)
    if math.floor(setsPage.resetSlider:GetValue() or -1) ~= seconds then setsPage.resetSlider:SetValue(seconds) end
end

--- Refreshes the set list and the editor of the selected set.
function OptionsSets.RefreshSets()
    if not setsPage then return end
    local sets = Sets()
    local resolved = ns.Ring.GetSets()
    if selected > #sets then selected = math.max(1, #sets) end

    for i = 1, ns.Sets.MAX do
        local b = ListButton(i)
        local set = sets[i]
        if set then
            b.name:SetText(set.name)
            b.setIcon:SetTexture((resolved[i] and resolved[i].icon) or (MEDIA .. "Logo-Mask"))
            local key = GetBindingKey(ns.Ring.SetBindingAction(i))
            b.key:SetText(key and KeyText(key) or "")
            for k = 1, ns.Sets.MAX_TOTEMS do
                local slot = resolved[i] and resolved[i].slots[k]
                local m = b.minis[k]
                m.icon:SetTexture(slot and slot.icon)
                m.icon:SetShown(slot and slot.icon ~= nil)
                m.icon:SetDesaturated(slot and slot.status ~= "ready" or false)
                m.ring:SetShown(k <= math.max(4, #set.list))
            end
            b.glow:SetShown(i == selected)
            local active = ns.charDB.activeSet == i
            b.star.icon:SetDesaturated(not active)
            b.star.icon:SetAlpha(active and 1 or 0.35)
            b:Show()
        else
            b:Hide()
        end
    end
    setsPage.empty:SetShown(#sets == 0)
    setsPage.autoSwitch:SetChecked(ns.charDB.autoSwitch)
    OptionsSets.RefreshReset()
    -- "new set" directly below the last set
    setsPage.new:ClearAllPoints()
    setsPage.new:SetPoint("TOPLEFT", 22, -66 - math.min(#sets, ns.Sets.MAX - 1) * 50 - 4)
    setsPage.new:SetEnabled(#sets < ns.Sets.MAX)
    setsPage.autoSwitch:ClearAllPoints()
    setsPage.autoSwitch:SetPoint("TOPLEFT", setsPage.new, "BOTTOMLEFT", 2, -16)
    setsPage.new:SetAlpha(#sets < ns.Sets.MAX and 1 or 0.5)

    local editor = setsPage.editor
    local set = sets[selected]
    editor:SetShown(set ~= nil)
    if not set then return end
    if not editor.name:HasFocus() then editor.name:SetText(set.name) end
    local resolvedSet = resolved[selected]
    editor.iconButton.icon:SetTexture((resolvedSet and resolvedSet.icon) or (MEDIA .. "Logo-Mask"))
    local slots = resolved[selected] and resolved[selected].slots or {}
    local isCall = set.behavior == "call"
    for k = 1, ns.Sets.MAX_TOTEMS do
        local b = TotemRow(editor, k)
        local entry, slot = set.list[k], slots[k]
        if entry and slot then
            b.symbol:SetTexture(MEDIA .. "Symbol-" .. slot.element)
            b.icon:SetTexture(slot.icon)
            b.icon:SetDesaturated(slot.status ~= "ready")
            local text = slot.name
            if entry.rank and slot.rankLabel then text = text .. " (" .. L.RANK .. " " .. slot.rankLabel .. ")" end
            b.totem:SetText(text)
            if slot.status == "ready" then b.totem:SetTextColor(unpack(ns.Options.TEXT)) else b.totem:SetTextColor(0.6, 0.6, 0.6) end
            b.call:SetShown(isCall)
            b.call:SetChecked(entry.call and true or false)
            b.up:SetEnabled(k > 1)
            b.up:SetAlpha(k > 1 and 1 or 0.3)
            b.down:SetEnabled(k < #set.list)
            b.down:SetAlpha(k < #set.list and 1 or 0.3)
            b:Show()
        else
            b:Hide()
        end
    end
    local full = #set.list >= ns.Sets.MAX_TOTEMS
    editor.lower:ClearAllPoints()
    editor.lower:SetPoint("TOPLEFT", 0, -36 - #set.list * ROW_STEP - (full and 14 or 50))
    editor.add:SetShown(not full)
    editor.add:ClearAllPoints()
    editor.add:SetPoint("TOPLEFT", 74, -36 - #set.list * ROW_STEP)
    -- long sets: the hint follows the lower block and the page scrolls
    local bottom = 62 + 36 + #set.list * ROW_STEP + (full and 14 or 50) + 206
    setsPage.hint:ClearAllPoints()
    setsPage.hint:SetPoint("TOP", setsPage, "TOPLEFT", ns.Options.WIDTH / 2, -bottom - 6)
    setsPage:SetHeight(math.max(setsPage.baseHeight or 0, bottom + 34))
    ns.Options.UpdateScroll(setsPage)

    editor.resetRow:SetShown(set.behavior == "sequence")
    for _, b in ipairs(editor.behaviors) do
        b.glow:SetShown(b.behavior == set.behavior)
        if b.behavior == set.behavior then
            local text = b.description
            if b.behavior == "call" and not ns.Sets.CallSpellKnown() then
                text = text .. "\n|cffff6060" .. L.SETS_CALL_MISSING .. "|r"
            end
            editor.behaviorText:SetText(text)
        end
    end
    for _, c in ipairs(editor.auto) do
        c:SetChecked(set.auto and set.auto[c.situation] and true or false)
        c:SetAlpha(ns.charDB.autoSwitch and 1 or 0.4)
    end
end

-- Key bindings page --------------------------------------------------------

local KEY_STEP = 34

--- Vertical position of key row `i`.
local function KeyRowY(i)
    return -96 - (i - 1) * KEY_STEP
end

--- Key row `i`: action, two key fields, clear button.
local function KeyRow(i)
    local row = keyRows[i]
    if row then return row end
    local y = KeyRowY(i)
    row = {}
    row.label = Text(keysPage, 15)
    row.label:SetPoint("TOPLEFT", 30, y - 6)
    row.label:SetWidth(240)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    -- hovering the action name explains the key
    row.hit = CreateFrame("Button", nil, keysPage)
    row.hit:SetSize(240, 24)
    row.hit:SetPoint("TOPLEFT", 28, y - 2)
    row.hit:SetScript("OnEnter", function(self)
        if not row.description then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(row.label:GetText())
        GameTooltip:AddLine(row.description, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    row.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.key1 = KeyField(keysPage, 140)
    row.key1:SetPoint("TOPLEFT", 290, y)
    row.key2 = KeyField(keysPage, 140)
    row.key2:SetPoint("TOPLEFT", 444, y)
    row.clear = PlateButton(keysPage, 76, 30, L.KEYS_CLEAR, function() ClearAction(row.action) end)
    row.clear:SetPoint("TOPLEFT", 598, y + 1)
    keyRows[i] = row
    return row
end

--- Tab "Keys".
function OptionsSets.CreateKeysPage(page)
    keysPage = page
    local function Header(x, text)
        local fs = Text(page, 13, ns.Options.TEXT)
        fs:SetPoint("TOPLEFT", x, -68)
        fs:SetText(text)
    end
    Header(30, L.KEYS_ACTION)
    -- folded groups: field keys 1-8 and the keys of the single sets (one open at a time)
    page.fieldsFold = ns.Options.PlateButton(page, 340, 30, "", function()
        page.showFields = not page.showFields
        if page.showFields then page.showSetKeys = false end
        OptionsSets.RefreshKeys()
    end)
    page.fieldsFold.text:SetFont("Fonts\\FRIZQT__.TTF", 13, "")
    page.advanced = ns.Options.PlateButton(page, 340, 30, "", function()
        page.showSetKeys = not page.showSetKeys
        if page.showSetKeys then page.showFields = false end
        OptionsSets.RefreshKeys()
    end)
    page.advanced.text:SetFont("Fonts\\FRIZQT__.TTF", 13, "")
    Header(290, L.KEYS_KEY1)
    Header(444, L.KEYS_KEY2)
    local hint = Text(page, 11, ns.Options.MUTED)
    hint:SetPoint("BOTTOM", 0, 14)
    hint:SetWidth(660)
    hint:SetText(L.KEYS_HINT)
end

--- Refreshes all key rows (base keys, fields 1-8, set keys).
function OptionsSets.RefreshKeys()
    if not keysPage then return end
    -- layout: base rows, fold "fields" (+ 8 rows), fold "set keys" (+ set rows)
    local layout = {
        { action = "CLICK TotemrufSelectButton:LeftButton", label = L.BINDING_SELECT, description = L.KEYDESC_SELECT },
        { action = "CLICK TotemrufActiveSetButton:LeftButton", label = L.BINDING_ACTIVE_SET, description = L.KEYDESC_ACTIVE },
        { action = "CLICK TotemrufNextSetButton:LeftButton", label = L.BINDING_NEXT_SET, description = L.KEYDESC_NEXT },
        { action = "CLICK TotemrufPrevSetButton:LeftButton", label = L.BINDING_PREVIOUS_SET, description = L.KEYDESC_PREVIOUS },
        { fold = keysPage.fieldsFold, open = keysPage.showFields, label = L.KEYS_FIELDS },
    }
    if keysPage.showFields then
        for k = 1, ns.Keys.FIELDS do
            layout[#layout + 1] = { action = ns.Keys.FieldAction(k), label = L.BINDING_FIELD .. " " .. k,
                description = L.KEYDESC_FIELD }
        end
    end
    if #Sets() > 0 then
        layout[#layout + 1] = { fold = keysPage.advanced, open = keysPage.showSetKeys, label = L.KEYS_ADVANCED }
        if keysPage.showSetKeys then
            for i, set in ipairs(Sets()) do
                layout[#layout + 1] = { action = ns.Ring.SetBindingAction(i), label = L.BINDING_SET .. " – " .. set.name,
                    description = L.KEYDESC_SET }
            end
        end
    else
        keysPage.advanced:Hide()
    end

    local used = {}
    for index, spec in ipairs(layout) do
        if spec.fold then
            spec.fold.text:SetText((spec.open and "– " or "+ ") .. spec.label)
            spec.fold:ClearAllPoints()
            spec.fold:SetPoint("TOPLEFT", 28, KeyRowY(index) + 2)
            spec.fold:Show()
        else
            local row = KeyRow(index)
            used[index] = true
            row.action, row.description = spec.action, spec.description
            row.label:SetText(spec.label)
            SetKeyField(row.key1, spec.action, 1)
            SetKeyField(row.key2, spec.action, 2)
            row.label:Show(); row.key1:Show(); row.key2:Show(); row.clear:Show(); row.hit:Show()
        end
    end
    for index, row in pairs(keyRows) do
        if not used[index] then
            row.label:Hide(); row.key1:Hide(); row.key2:Hide(); row.clear:Hide(); row.hit:Hide()
        end
    end
end
