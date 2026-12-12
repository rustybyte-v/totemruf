-- Client/Minimap.lua
-- Minimap button: left click opens the settings, right click toggles a ring
-- preview, dragging moves it around the minimap. Shown or hidden via the
-- option db.minimap.show; its angle is saved in db.minimap.angle.
local _, ns = ...

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local L = ns.L
local button

--- Places the button on the minimap edge at the saved angle.
local function UpdatePosition()
    local angle = math.rad(ns.db.minimap.angle or 220)
    local radius = Minimap:GetWidth() / 2 + 10
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

--- While dragging: the angle follows the cursor.
local function OnDragUpdate()
    local mx, my = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    cx, cy = cx / scale, cy / scale
    ns.db.minimap.angle = math.deg(math.atan2(cy - my, cx - mx))
    UpdatePosition()
end

--- Creates the button (once, on first use).
local function Create()
    button = CreateFrame("Button", "TotemrufMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetPoint("CENTER")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER")
    icon:SetTexture(ns.Themes.MEDIA .. "Logo-Compact")

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    button:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            if ns.Ring.IsPreview() then
                ns.Ring.SetPreview(nil)
            else
                ns.Ring.SetPreview("element")
            end
        else
            ns.Options.Toggle()
        end
    end)
    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", OnDragUpdate) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Totemruf")
        local active = ns.ActiveSetName and ns.ActiveSetName()
        if active then GameTooltip:AddLine(L.MINIMAP_ACTIVE:format(active), 1, 0.82, 0) end
        GameTooltip:AddLine(L.MINIMAP_LEFT, 1, 1, 1)
        GameTooltip:AddLine(L.MINIMAP_RIGHT, 1, 1, 1)
        GameTooltip:AddLine(L.MINIMAP_DRAG, 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

--- Shows or hides the button according to the settings.
function MinimapButton.Apply()
    if not ns.db.minimap.show then
        if button then button:Hide() end
        return
    end
    if not button then Create() end
    UpdatePosition()
    button:Show()
end
