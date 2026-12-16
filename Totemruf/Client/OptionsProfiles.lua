-- Client/OptionsProfiles.lua
-- Page "Profiles" of the settings window: choose, create, copy, rename and
-- delete profiles; share a profile as text (export / import with preview).
-- The profile logic lives in Core/Profiles.lua and Client/Init.lua.
local _, ns = ...

local OptionsProfiles = {}
ns.OptionsProfiles = OptionsProfiles

local L = ns.L
local MEDIA = ns.Themes.MEDIA
local Skin = ns.Skin
local FONT = "Fonts\\FRIZQT__.TTF"

local page
-- Layout (page coordinates): list left, action grid right, share below.
local LIST_TOP, ROW_STEP = -124, 30
local GRID_X, BUTTON_W, BUTTON_H, GAP = 322, 170, 32, 12
local SHARE_Y = -316
local listButtons = {}
local confirm -- pending two-click action: "delete" / "recommended"

-- Shortcuts to the shared window helpers (Client/Options.lua).
local function Text(...) return ns.Options.Text(...) end
local function PlateButton(...) return ns.Options.PlateButton(...) end
local function Notice(msg) ns.Options.Notice(msg) end

--- Shows the text of a profile error reason.
local function Problem(reason)
    Notice(L["PROFILE_ERR_" .. tostring(reason)] or tostring(reason))
end

-- Dark field with a thin border (behind the background, like the sets page).
local function Field(frame)
    local border = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    Skin.Color(border, { 0.55, 0.42, 0.22, 0.9 }, { 0.30, 0.27, 0.24, 1 })
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    Skin.Color(bg, { 0.05, 0.04, 0.03, 0.85 }, { 0.035, 0.05, 0.085, 0.9 })
end

-- Edit box that only takes the keyboard while it has focus (never blocks
-- movement keys); Escape and Enter give the focus back.
local function EditBox(parent, multiLine)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetAutoFocus(false)
    e:SetMultiLine(multiLine and true or false)
    e:SetFont(FONT, multiLine and 11 or 14, "")
    e:SetTextColor(unpack(ns.Options.TEXT))
    e:SetTextInsets(6, 6, 4, 4)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    if not multiLine then e:SetScript("OnEnterPressed", e.ClearFocus) end
    return e
end

-- Label that always stays inside its plate: the font shrinks until it fits.
local function FitLabel(button, label)
    button.text:SetText(label)
    local maxWidth = button:GetWidth() - 30
    for size = 13, 9, -1 do
        button.text:SetFont(FONT, size, "")
        if (button.text:GetStringWidth() or 0) <= maxWidth then return end
    end
end

--- Resets the "click again to confirm" state of delete / recommended sets.
local function ResetConfirm()
    confirm = nil
    FitLabel(page.delete, L.PROFILE_DELETE)
    FitLabel(page.recommended, L.PROFILE_RECOMMENDED)
end

-- Runs a profile action, shows its problem or refreshes the page.
local function Run(ok, reason)
    ResetConfirm()
    if ok then
        Notice("")
        OptionsProfiles.Refresh()
    else
        Problem(reason)
    end
    return ok
end

-- Profile list ---------------------------------------------------------------------

--- Entry `i` of the profile list; a click selects the profile.
local function ListButton(i)
    local b = listButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, page)
    b:SetSize(266, 28)
    b:SetPoint("TOPLEFT", 30, LIST_TOP - (i - 1) * ROW_STEP)
    Field(b)
    b.glow = b:CreateTexture(nil, "ARTWORK", nil, 1)
    Skin.Set(b.glow, "SetTexture", "ListSelected")
    b.glow:SetAllPoints()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    Skin.Set(hl, "SetTexture", "ListSelected")
    hl:SetAllPoints()
    hl:SetAlpha(0.4)
    b.text = Text(b, 14)
    b.text:SetPoint("LEFT", 12, 0)
    b.text:SetPoint("RIGHT", -12, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b:SetScript("OnClick", function(self)
        if self.name ~= ns.ProfileName() then Run(ns.SelectProfile(self.name)) end
    end)
    listButtons[i] = b
    return b
end

-- Import preview ------------------------------------------------------------------

--- Preview line of the import field (profile name, sets, design or the error).
local function UpdatePreview()
    local text = page.share:GetText() or ""
    page.preview:SetTextColor(unpack(ns.Options.MUTED))
    if text:match("^%s*$") then
        page.preview:SetText(L.PROFILE_PASTE_HINT)
        page.import:SetAlpha(0.5)
        return
    end
    local profile, name = ns.CheckImport(text)
    if profile then
        local theme = ns.Themes.Get(profile.theme)
        page.preview:SetTextColor(0.55, 0.85, 0.45)
        page.preview:SetText(L.PROFILE_PREVIEW:format(name or L.PROFILE_IMPORT_NAME, #profile.sets,
            theme and theme.labelKey and L[theme.labelKey] or profile.theme))
        page.import:SetAlpha(1)
    else
        page.preview:SetTextColor(1, 0.45, 0.35)
        page.preview:SetText(L["PROFILE_ERR_" .. tostring(name)] or "")
        page.import:SetAlpha(0.5)
    end
end

-- Page ------------------------------------------------------------------------------

--- Tab "Profiles".
function OptionsProfiles.CreatePage(p)
    page = p
    local WIDTH = ns.Options.WIDTH
    local Section = ns.Options.Section

    -- Profiles (left: list, right: actions in a grid of equal buttons)
    Section(page, 14, -56, L.PROFILE_SECTION, WIDTH - 28, L.NOTE_PROFILES)
    page.active = Text(page, 13, ns.Options.MUTED)
    page.active:SetPoint("TOPLEFT", 32, -100)

    local function Action(label, column, row, onClick)
        local b = PlateButton(page, BUTTON_W, BUTTON_H, label, onClick)
        FitLabel(b, label)
        b:SetPoint("TOPLEFT", GRID_X + column * (BUTTON_W + GAP), LIST_TOP - row * 42)
        return b
    end
    page.new = Action(L.PROFILE_NEW, 0, 0, function() Run(ns.NewProfile(false)) end)
    page.copy = Action(L.PROFILE_COPY, 1, 0, function() Run(ns.NewProfile(true)) end)

    page.name = EditBox(page, false)
    page.name:SetSize(BUTTON_W - 8, BUTTON_H - 4)
    page.name:SetPoint("TOPLEFT", GRID_X + 4, LIST_TOP - 42 - 2)
    page.name:SetMaxLetters(ns.Profiles.MAX_NAME)
    Field(page.name)
    page.rename = Action(L.PROFILE_RENAME, 1, 1, function()
        page.name:ClearFocus()
        Run(ns.RenameProfile(page.name:GetText()))
    end)
    page.name:HookScript("OnEnterPressed", function() page.rename:Click() end)

    page.delete = Action(L.PROFILE_DELETE, 0, 2, function()
        if confirm ~= "delete" then
            ResetConfirm()
            confirm = "delete"
            FitLabel(page.delete, L.PROFILE_DELETE_CONFIRM)
            return
        end
        Run(ns.DeleteProfile())
    end)
    page.recommended = Action(L.PROFILE_RECOMMENDED, 1, 2, function()
        if confirm ~= "recommended" then
            ResetConfirm()
            confirm = "recommended"
            FitLabel(page.recommended, L.PROFILE_RECOMMENDED_CONFIRM)
            return
        end
        Run(ns.LoadRecommendedSets())
    end)
    local desc = Text(page, 11, ns.Options.MUTED)
    desc:SetPoint("TOPLEFT", GRID_X + 4, LIST_TOP - 3 * 42 - 2)
    desc:SetWidth(2 * BUTTON_W + GAP - 4)
    desc:SetJustifyH("LEFT")
    desc:SetText(L.PROFILE_RECOMMENDED_DESC)

    -- Share (export / import): text field left, buttons right
    Section(page, 14, SHARE_Y, L.PROFILE_SHARE, WIDTH - 28, L.NOTE_SHARE)
    local boxTop, boxW, boxH = SHARE_Y - 44, WIDTH - 60 - BUTTON_W - GAP, 96
    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetPoint("TOPLEFT", 30, boxTop)
    scroll:SetSize(boxW, boxH)
    -- frame of the text field on its own holder behind it: a scroll frame
    -- clips its own edges, the bottom line went missing
    local holder = CreateFrame("Frame", nil, page)
    holder:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
    holder:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 0, 0)
    holder:SetFrameLevel(math.max(0, (scroll:GetFrameLevel() or 1) - 1))
    Field(holder)
    page.share = EditBox(scroll, true)
    page.share:SetWidth(boxW)
    page.share:SetMaxLetters(ns.Codec.MAX_TEXT)
    scroll:SetScrollChild(page.share)
    -- no scroll bar: the mouse wheel scrolls, Ctrl+A / Ctrl+C work on the whole text
    scroll:EnableMouse(true)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseDown", function() page.share:SetFocus() end)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange() or 0
        local y = (self:GetVerticalScroll() or 0) - delta * 24
        self:SetVerticalScroll(math.max(0, math.min(range, y)))
    end)
    page.share:SetScript("OnTextChanged", function(_, userInput)
        if userInput then UpdatePreview() end
    end)

    local buttonsX = 30 + boxW + GAP
    page.export = PlateButton(page, BUTTON_W, BUTTON_H, L.PROFILE_EXPORT, function()
        scroll:SetVerticalScroll(0)
        page.share:SetText(ns.ExportProfile())
        page.share:SetFocus()
        page.share:SetCursorPosition(0)
        page.share:HighlightText()
        page.preview:SetTextColor(0.55, 0.85, 0.45)
        page.preview:SetText(L.PROFILE_EXPORT_DONE)
        page.import:SetAlpha(0.5)
    end)
    page.export.text:SetFont(FONT, 13, "")
    page.export:SetPoint("TOPLEFT", buttonsX, boxTop)
    page.import = PlateButton(page, BUTTON_W, BUTTON_H, L.PROFILE_IMPORT, function()
        page.share:ClearFocus()
        local ok, result = ns.ImportProfile(page.share:GetText())
        if not ok then
            Problem(result)
            return
        end
        page.share:SetText("")
        OptionsProfiles.Refresh()
        Notice("")
        page.preview:SetTextColor(0.55, 0.85, 0.45)
        page.preview:SetText(L.PROFILE_IMPORTED:format(result))
    end)
    page.import.text:SetFont(FONT, 13, "")
    page.import:SetPoint("TOPLEFT", buttonsX, boxTop - 42)

    page.preview = Text(page, 12)
    page.preview:SetPoint("TOPLEFT", 32, boxTop - boxH - 10)
    page.preview:SetWidth(WIDTH - 64)
    page.preview:SetJustifyH("LEFT")
end

--- Refreshes the list, the name field and the buttons.
function OptionsProfiles.Refresh()
    if not page then return end
    local current = ns.ProfileName()
    page.active:SetText(L.PROFILE_ACTIVE:format(current))
    local names = ns.ProfileList()
    for i, name in ipairs(names) do
        local b = ListButton(i)
        b.name = name
        b.text:SetText(name)
        b.glow:SetShown(name == current)
        b:Show()
    end
    for i = #names + 1, #listButtons do listButtons[i]:Hide() end
    local standard = current == ns.Profiles.DEFAULT_NAME
    page.name:SetText(current)
    page.name:EnableMouse(not standard)
    page.name:SetAlpha(standard and 0.5 or 1)
    page.rename:SetAlpha(standard and 0.5 or 1)
    page.delete:SetAlpha(standard and 0.5 or 1)
    local full = ns.Profiles.Count(TotemrufDB.profiles) >= ns.Profiles.MAX
    page.new:SetAlpha(full and 0.5 or 1)
    page.copy:SetAlpha(full and 0.5 or 1)
    ResetConfirm()
    UpdatePreview()
end
