-- Client/IconPicker.lua
-- Icon picker for sets: the Blizzard icon selection of the macro window,
-- shaman icons (totems, utility spells) first. A click takes the icon at
-- once; the first cell "Auto" keeps the icon of the first totem. The client
-- only hands out icon file IDs (no names), so there is no search.
local _, ns = ...

local IconPicker = {}
ns.IconPicker = IconPicker

local L = ns.L
local MEDIA = ns.Themes.MEDIA
local Skin = ns.Skin
local COLS, ROWS, CELL = 6, 7, 40
local WIDTH, HEIGHT = 36 + COLS * CELL, 114 + ROWS * CELL

local frame, cells
local icons      -- list of icons (file IDs or paths); built once
local offset = 0 -- first visible row
local onPick, current, autoIcon

--- Adds an icon once (legacy icon names get the Interface\Icons path).
local function Add(list, seen, icon)
    if type(icon) == "string" and not icon:find("[\\/]") then icon = "Interface\\Icons\\" .. icon end
    icon = ns.Sets.CleanIcon(icon)
    if icon and not seen[icon] then
        seen[icon] = true
        list[#list + 1] = icon
    end
end

-- Shaman icons first, then everything the macro window offers.
local function Collect()
    local list, seen = {}, {}
    for _, element in ipairs(ns.Elements.list) do
        for _, slot in ipairs((ns.catalogByElement or {})[element.key] or {}) do Add(list, seen, slot.icon) end
    end
    for _, u in ipairs(ns.utility or {}) do Add(list, seen, u.icon) end
    for _, name in ipairs({ "GetLooseMacroIcons", "GetMacroIcons", "GetLooseMacroItemIcons", "GetMacroItemIcons" }) do
        local fill = _G[name]
        if type(fill) == "function" then
            local t = {}
            if pcall(fill, t) then
                for _, icon in ipairs(t) do Add(list, seen, icon) end
            end
        end
    end
    return list
end

--- Last scroll row (the first cell is "Auto").
local function MaxOffset()
    -- the first cell is "Auto": icons fill the cells after it
    return math.max(0, math.ceil((#icons + 1) / COLS) - ROWS)
end

--- Fills the grid from the current scroll row.
local function Refresh()
    offset = math.max(0, math.min(offset, MaxOffset()))
    for i, cell in ipairs(cells) do
        local index = offset * COLS + i - 1 -- 0 = "Auto"
        if index == 0 then
            cell.value = false
            -- "Auto": round icon of the first totem (own texture: a masked
            -- texture stays masked, the other icons are square)
            if not cell.round then
                cell.round = cell:CreateTexture(nil, "ARTWORK")
                cell.round:SetSize(CELL - 4, CELL - 4)
                cell.round:SetPoint("CENTER")
                ns.RoundIcon(cell.round)
            end
            cell.round:SetTexture(autoIcon or (MEDIA .. "Logo-Mask"))
            cell.round:Show()
            cell.icon:Hide()
            cell.auto:Show()
            cell.glow:SetShown(current == nil)
            cell:Show()
        elseif icons[index] then
            cell.value = icons[index]
            cell.icon:SetTexture(icons[index])
            cell.icon:Show()
            if cell.round then cell.round:Hide() end
            cell.auto:Hide()
            cell.glow:SetShown(current == icons[index])
            cell:Show()
        else
            cell:Hide()
        end
    end
    frame.position:SetText(("%d / %d"):format(offset + 1, MaxOffset() + 1))
end

--- Takes an icon (nil = automatic) and reports it.
local function Pick(value)
    current = value or nil
    if onPick then onPick(current) end
    Refresh()
end

--- Creates the picker window (once).
local function Create(parent)
    frame = CreateFrame("Frame", "TotemrufIconPicker", parent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:Hide()
    tinsert(UISpecialFrames, "TotemrufIconPicker")
    local border = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", -2, 2)
    border:SetPoint("BOTTOMRIGHT", 2, -2)
    border:SetColorTexture(0.72, 0.55, 0.28, 1)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.08, 0.07, 0.05, 0.98)

    local title = ns.Options.Text(frame, 16, { 1.0, 0.86, 0.55 })
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText(L.ICON_PICK)
    frame.position = ns.Options.Text(frame, 11, ns.Options.MUTED)
    frame.position:SetPoint("TOPRIGHT", -16, -18)

    cells = {}
    for r = 1, ROWS do
        for c = 1, COLS do
            local cell = CreateFrame("Button", nil, frame)
            cell:SetSize(CELL - 4, CELL - 4)
            cell:SetPoint("TOPLEFT", 18 + (c - 1) * CELL, -44 - (r - 1) * CELL)
            cell.icon = cell:CreateTexture(nil, "ARTWORK")
            cell.icon:SetAllPoints()
            cell.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            cell.auto = ns.Options.Text(cell, 10, { 1, 0.95, 0.8 })
            cell.auto:SetPoint("BOTTOM", 0, 1)
            cell.auto:SetText(L.ICON_AUTO_SHORT)
            cell.glow = cell:CreateTexture(nil, "OVERLAY")
            Skin.Set(cell.glow, "SetTexture", "ListSelected")
            cell.glow:SetPoint("TOPLEFT", -3, 3)
            cell.glow:SetPoint("BOTTOMRIGHT", 3, -3)
            local hl = cell:CreateTexture(nil, "HIGHLIGHT")
            Skin.Set(hl, "SetTexture", "ListSelected")
            hl:SetPoint("TOPLEFT", -3, 3)
            hl:SetPoint("BOTTOMRIGHT", 3, -3)
            hl:SetAlpha(0.5)
            cell:SetScript("OnClick", function(self) Pick(self.value) end)
            cells[#cells + 1] = cell
        end
    end
    frame:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta
        Refresh()
    end)

    local hint = ns.Options.Text(frame, 11, ns.Options.MUTED)
    hint:SetPoint("TOP", 0, -50 - ROWS * CELL)
    hint:SetText(L.ICON_SCROLL)
    local close = ns.Options.PlateButton(frame, WIDTH - 36, 30, L.ICON_CLOSE, function() frame:Hide() end)
    close.text:SetFont("Fonts\\FRIZQT__.TTF", 13, "")
    close:SetPoint("BOTTOM", 0, 14)
end

-- Opens the picker next to `anchor`. value: current own icon (nil = auto),
-- auto: icon of the first totem, callback(icon or nil) on every pick.
function IconPicker.Open(anchor, value, auto, callback)
    if not frame then Create(TotemrufOptions or anchor:GetParent()) end -- not inside the clipping scroll area
    icons = icons or Collect()
    current, autoIcon, onPick = value, auto, callback
    -- start on the row of the chosen icon
    offset = 0
    for i, icon in ipairs(icons) do
        if icon == value then offset = math.floor(i / COLS) end
    end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 12, 4)
    frame:SetClampedToScreen(true)
    Refresh()
    frame:Show()
end

--- Closes the picker.
function IconPicker.Close()
    if frame then frame:Hide() end
end

--- True while the picker is open.
---@return boolean
function IconPicker.IsShown()
    return frame ~= nil and frame:IsShown()
end
