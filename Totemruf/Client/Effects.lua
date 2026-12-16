-- Client/Effects.lua
-- "Call" animation: when a totem placed through Totemruf succeeds, the logo
-- mask appears, its eyes flare up and two sound rings spread out. Display
-- only (no secure frames), so it also plays in combat. Option: db.callEffect.
local _, ns = ...

local Effects = {}
ns.Effects = Effects

local MEDIA = ns.Themes.MEDIA
local SIZE = 72
local frame, groups

--- Adds an alpha animation to a group.
local function Alpha(group, from, to, duration, delay)
    local a = group:CreateAnimation("Alpha")
    a:SetFromAlpha(from)
    a:SetToAlpha(to)
    a:SetDuration(duration)
    a:SetStartDelay(delay or 0)
    return a
end

--- Adds a scale animation to a group (modern and legacy animation API).
local function Scale(group, from, to, duration, delay)
    local a = group:CreateAnimation("Scale")
    if a.SetScaleFrom then
        a:SetScaleFrom(from, from)
        a:SetScaleTo(to, to)
    else
        a:SetScale(to / from, to / from)
    end
    a:SetDuration(duration)
    a:SetStartDelay(delay or 0)
    return a
end

--- Creates the effect frame and its animation groups (once).
local function Create()
    frame = CreateFrame("Frame", "TotemrufCallEffect", UIParent)
    frame:SetSize(SIZE, SIZE)
    frame:SetFrameStrata("HIGH")
    frame:Hide()
    groups = {}

    local mask = frame:CreateTexture(nil, "ARTWORK")
    frame.mask = mask
    mask:SetAllPoints()
    mask:SetTexture(MEDIA .. "Logo-Mask")
    mask:SetAlpha(0)
    local g = mask:CreateAnimationGroup()
    Alpha(g, 0, 1, 0.12)
    Alpha(g, 1, 0, 0.35, 0.65)
    groups[#groups + 1] = g

    local eyes = frame:CreateTexture(nil, "OVERLAY")
    eyes:SetAllPoints()
    eyes:SetTexture(MEDIA .. "Logo-MaskEyes")
    eyes:SetBlendMode("ADD")
    eyes:SetAlpha(0)
    g = eyes:CreateAnimationGroup()
    Alpha(g, 0, 1, 0.15, 0.05)
    Alpha(g, 1, 0, 0.6, 0.35)
    groups[#groups + 1] = g

    for i = 1, 2 do
        local ring = frame:CreateTexture(nil, "BACKGROUND")
        ring:SetSize(SIZE * 1.6, SIZE * 1.6)
        ring:SetPoint("CENTER")
        ring:SetTexture(MEDIA .. "WaveRing")
        ring:SetBlendMode("ADD")
        ring:SetAlpha(0)
        g = ring:CreateAnimationGroup()
        local delay = 0.1 + (i - 1) * 0.22
        Scale(g, 0.5, 1.7, 0.75, delay)
        Alpha(g, 0, 0.9, 0.1, delay)
        Alpha(g, 0.9, 0, 0.6, delay + 0.15)
        groups[#groups + 1] = g
    end
    -- the longest group hides the frame afterwards
    groups[#groups]:SetScript("OnFinished", function() frame:Hide() end)
end

--- Plays the animation at the ring center (ring design) or at the bar's
--- logo (bar design).
function Effects.Play()
    if not ns.db or not ns.db.callEffect then return end
    if not frame then Create() end
    local anchor = (ns.Ring.GetMode() == "bar") and ns.Bar.GetHandle() or ns.Ring.GetDisplay()
    if not anchor then return end
    frame:SetScale(ns.Ring.GetMode() == "bar" and ns.Settings.ClampBarScale(ns.db.barScale)
        or ns.Settings.ClampScale(ns.db.scale))
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", anchor, "CENTER")
    local style = ns.Ring.GetMode() == "bar" and ns.db.barStyle or ns.db.style
    frame.mask:SetDesaturated(style == "dark") -- dark style: gray logo
    frame:Show()
    for _, g in ipairs(groups) do
        g:Stop()
        g:Play()
    end
end
