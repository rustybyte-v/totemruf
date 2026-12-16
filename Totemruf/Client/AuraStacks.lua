-- Client/AuraStacks.lua
-- Stack display of an own buff that also works in combat. This client refuses
-- addons every read of auras in combat, but its own aura container may read
-- them: it writes the stack count into an invisible status bar ("driver")
-- here. Nothing in Lua ever sees the number. One step of the driver is wider
-- than the whole display, and a clipping window hangs at the end of its fill
-- for every stack: with each stack the next window slides over the display
-- and uncovers what was drawn into it. With the last stack the other windows
-- have slid past the display, so only what was drawn for that stack is left:
-- nothing overlaps, whatever order the client draws the frames in.
--
--   driver fill   |=====>            (2 stacks)
--   window 1      [........display........]      uncovered
--   window 2               [display...]          uncovered
--   window 3   [......]     display              not there yet
--   full:                   display  [window 1]   past it, only the last is left
--
-- Used by the Maelstrom display (Client/Combat.lua); out of combat that
-- reads the buff itself.
local _, ns = ...

local AuraStacks = {}
ns.AuraStacks = AuraStacks

local STEP = 600  -- width of one stack on the driver; wider than any display
local TEMPLATE = "CustomAuraContainerTemplate"
-- frames that hang on restricted ones need the template of the client
local INNER = "DisableUntrustedLayoutScriptsTemplate"
local SLOT = "stacks"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local REFRESH = 5 -- seconds between two requests to look again (late procs)

AuraStacks.status = "not used" -- for /totemruf info

--- True when this client has the aura container (loads its addon if needed).
---@return boolean
local function Available()
    if not (C_XMLUtil and C_XMLUtil.GetTemplateInfo) then return false end
    if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer") end
    local ok, info = pcall(C_XMLUtil.GetTemplateInfo, TEMPLATE)
    return ok and info ~= nil
end

--- Spell IDs as the set the container expects.
local function IDSet(ids)
    local set = {}
    for _, id in ipairs(ids) do set[id] = true end
    return set
end

--- Builds the driver and the windows inside the container's button.
local function Fill(button, holder, max, draw)
    button:SetSize(1, 1)
    button:SetPoint("CENTER", holder, "CENTER")
    local driver = CreateFrame("StatusBar", nil, button, INNER)
    driver:SetSize(STEP * max, 1)
    -- full, the fill ends half a step right of the center
    driver:SetPoint("RIGHT", holder, "CENTER", STEP / 2, 0)
    driver:SetStatusBarTexture(WHITE)
    driver:SetStatusBarColor(0, 0, 0, 0)
    driver:SetMinMaxValues(0, max)
    driver:SetValue(0)
    for i = 1, max do
        local window = CreateFrame("Frame", nil, button, INNER)
        -- the last window stays; the others end where the last stack begins
        window:SetSize(STEP * (i < max and max - i or 1), STEP)
        window:SetPoint("RIGHT", driver:GetStatusBarTexture(), "RIGHT", (max - i) * STEP, 0)
        window:SetClipsChildren(true)
        local canvas = CreateFrame("Frame", nil, window, INNER)
        canvas:SetAllPoints(holder)
        canvas:SetFrameLevel(holder:GetFrameLevel() + 2 + i)
        draw(i, canvas)
    end
    button:SetApplicationBar(driver, { minApplications = 0, maxApplications = max })
end

--- Creates a stack display (out of combat); nil where the client has no aura
--- container. It starts invisible, see Show.
---@param parent table frame the display belongs to (its center is the center here)
---@param ids number[] spell IDs of the buff
---@param max integer highest stack count
---@param draw fun(stack: integer, canvas: table) adds the textures of this stack; those of `max` replace all others
---@return table|nil stacks with Show(on), SetIDs(ids) and SetEnabled(on)
function AuraStacks.Create(parent, ids, max, draw)
    if not Available() then
        AuraStacks.status = "no aura container"
        return nil
    end
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetAllPoints(parent)
    holder:SetFrameLevel(parent:GetFrameLevel() + 4)
    holder:SetAlpha(0)
    local container, filled, problem
    local ok, err = pcall(function()
        container = CreateFrame("AuraContainer", nil, holder, TEMPLATE)
        container:SetSize(1, 1)
        container:SetPoint("CENTER", holder, "CENTER")
        container:SetFrameLevel(holder:GetFrameLevel() + 1)
        if container.SetEditModePreviewEnabled then container:SetEditModePreviewEnabled(false) end
        container:AddAuraSlot(SLOT, "HELPFUL", {
            candidateFilters = { includeSpellIDs = IDSet(ids) },
            initializeFrame = function(button)
                -- the container swallows errors of this function: keep them
                filled, problem = pcall(Fill, button, holder, max, draw)
            end,
        })
        assert(filled, problem or "button not made")
        container:SetUnit("player")
        container:SetEnabled(true)
    end)
    if not ok then
        holder:Hide()
        if container then pcall(container.SetEnabled, container, false) end
        AuraStacks.status = "failed: " .. tostring(err)
        return nil
    end
    AuraStacks.status = "ready"

    local stacks, asked = {}, nil
    --- Uncovers or hides the display; allowed in combat.
    function stacks.Show(on)
        holder:SetAlpha(on and 1 or 0)
        if on and (not asked or GetTime() - asked >= REFRESH) then
            asked = GetTime()
            pcall(container.UpdateAllAuras, container)
        end
    end
    --- Other spell IDs for the same buff (learned out of combat).
    function stacks.SetIDs(new)
        pcall(container.SetAuraSlotCandidateFilters, container, SLOT, { includeSpellIDs = IDSet(new) })
    end
    --- Switches the container off while another display is used (out of combat).
    function stacks.SetEnabled(on)
        holder:SetShown(on)
        pcall(container.SetEnabled, container, on)
    end
    return stacks
end
