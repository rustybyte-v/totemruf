-- Client/Skin.lua
-- Window skin ("bronze" | "night") for the settings window, and the rounded
-- night frame for the bar.
--
-- Widgets set their textures through Skin.Set; it remembers which texture
-- (by base name) each object shows, so Skin.Apply can switch them all at
-- once while the window is open. Only looks, no secure frames involved.
local _, ns = ...

local Skin = {}
ns.Skin = Skin

local MEDIA = ns.Themes.MEDIA

-- Base names with a "-Night" variant (tools/generate_media.py, night_media).
local NIGHT = {
    Plate = true, PlateSelected = true, Header = true, CheckBox = true, CheckMarkThin = true,
    Radio = true, RadioDot = true, Card = true, CardSelected = true, SliderTrack = true,
    SliderThumb = true, SliderFill = true, Panel = true, ScrollCap = true, ScrollThumb = true,
    ListSelected = true, IconRing = true, KeyCap = true,
}

local night = false
local used = {} -- object -> { method -> base name }

--- True while the night skin is active.
---@return boolean
function Skin.IsNight()
    return night
end

--- Texture path of a base name in the current skin.
---@param name string e.g. "Plate"
---@return string
function Skin.Path(name)
    if night and NIGHT[name] then return MEDIA .. name .. "-Night" end
    return MEDIA .. name
end

--- Sets a texture through the skin and remembers it for Skin.Apply.
---@param obj table texture or button
---@param method string "SetTexture" | "SetNormalTexture" | "SetCheckedTexture" | "SetThumbTexture"
---@param name string base name
function Skin.Set(obj, method, name)
    obj[method](obj, Skin.Path(name))
    used[obj] = used[obj] or {}
    used[obj][method] = name
end

local hooks = {}

--- Runs `fn(isNight)` now and after every skin change (colors that are no
--- texture, e.g. a backing or a scroll rail).
---@param fn fun(isNight: boolean)
function Skin.Hook(fn)
    hooks[#hooks + 1] = fn
    fn(night)
end

--- Switches every remembered texture to the skin of this style.
---@param style string|nil ns.db.style ("night" -> night skin, else bronze)
function Skin.Apply(style)
    local want = style == "night"
    if want == night then return end
    night = want
    for obj, methods in pairs(used) do
        for method, name in pairs(methods) do obj[method](obj, Skin.Path(name)) end
    end
    for _, fn in ipairs(hooks) do fn(night) end
end

-- Night frame: nine pieces of Frame-Night (128 px source from the designer's
-- sheet, tools/import_designer_atlas.py; cut at 3/8 = 12 px corners in game) --

local CUT = 12 / 32 -- share of the texture that forms a corner
local PIECES = {
    -- point, relative x/y sign, tex coords (left, right, top, bottom)
    { "TOPLEFT", 0, CUT, 0, CUT }, { "TOPRIGHT", 1 - CUT, 1, 0, CUT },
    { "BOTTOMLEFT", 0, CUT, 1 - CUT, 1 }, { "BOTTOMRIGHT", 1 - CUT, 1, 1 - CUT, 1 },
    { "TOP", CUT, 1 - CUT, 0, CUT }, { "BOTTOM", CUT, 1 - CUT, 1 - CUT, 1 },
    { "LEFT", 0, CUT, CUT, 1 - CUT }, { "RIGHT", 1 - CUT, 1, CUT, 1 - CUT },
    { "CENTER", CUT, 1 - CUT, CUT, 1 - CUT },
}
local CORNER = 12

--- Shows (or hides) a rounded night blue frame with a gold line behind a frame.
---@param frame table
---@param show boolean
---@param plain boolean|nil without the gold line (option "no border")
---@param inset number|nil pixels the plate stays inside the frame edge (default 0)
---@param alpha number|nil opacity of the plate (default 1)
function Skin.NightFrame(frame, show, plain, inset, alpha)
    local parts = frame.nightFrame
    if not parts then
        if not show then return end
        parts = {}
        for i, p in ipairs(PIECES) do
            local t = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
            t:SetTexCoord(p[2], p[3], p[4], p[5])
            parts[i] = t
        end
        local tl, tr, bl, br, top, bottom, left, right, center = unpack(parts)
        tl:SetSize(CORNER, CORNER); tr:SetSize(CORNER, CORNER)
        bl:SetSize(CORNER, CORNER); br:SetSize(CORNER, CORNER)
        top:SetPoint("TOPLEFT", tl, "TOPRIGHT"); top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
        bottom:SetPoint("TOPLEFT", bl, "TOPRIGHT"); bottom:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
        left:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); left:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
        right:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); right:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
        center:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT"); center:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")
        frame.nightFrame = parts
    end
    -- the corners carry the inset, the other pieces hang between them
    local d = inset or 0
    local tl, tr, bl, br = parts[1], parts[2], parts[3], parts[4]
    for _, t in ipairs({ tl, tr, bl, br }) do t:ClearAllPoints() end
    tl:SetPoint("TOPLEFT", d, -d)
    tr:SetPoint("TOPRIGHT", -d, -d)
    bl:SetPoint("BOTTOMLEFT", d, d)
    br:SetPoint("BOTTOMRIGHT", -d, d)
    local texture = MEDIA .. (plain and "Frame-NightPlain" or "Frame-Night")
    for _, t in ipairs(parts) do
        t:SetTexture(texture)
        t:SetAlpha(alpha or 1)
        t:SetShown(show)
    end
end

-- Masked square icons ---------------------------------------------------------

local CROP = 0.08 -- dark rim of game icons; must match ROUND_CROP in tools/generate_media.py

-- shape -> mask; all start CROP inside the edge (tools/generate_media.py)
local SHAPES = {
    square = "SquareMaskInset",
    rounded = "TileMaskInset",  -- moonlight
    slot = "SlotMaskInset",     -- style "native": action slot
    round = "CircleMaskInset",
    mist = "MistMaskInset",     -- style "mist": round with a feathered edge
}

--- Cut of a masked icon.
---@param texture table texture made by Skin.MaskedIcon or ns.RoundIcon
---@param shape string key of SHAPES
function Skin.IconShape(texture, shape)
    if texture.SetMask then texture:SetMask(MEDIA .. (SHAPES[shape] or SHAPES.square)) end
end

--- A square spell icon whose dark rim a mask cuts off. The client forbids
--- tex coords on masked textures, so the texture hangs larger than `owner`
--- on every side; the mask leaves exactly the owner's area visible.
---@param texture table
---@param owner table frame or region the icon fills
---@param size number edge length of the owner
---@return table texture
function Skin.MaskedIcon(texture, owner, size)
    if not texture.SetMask then
        texture:SetAllPoints(owner)
        texture:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
        return texture
    end
    local k = size * CROP / (1 - 2 * CROP)
    texture:SetPoint("TOPLEFT", owner, "TOPLEFT", -k, k)
    texture:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", k, -k)
    Skin.IconShape(texture, "square")
    return texture
end

-- Duration arc ------------------------------------------------------------------

--- A thin arc around a round icon that runs out with the time (a cooldown
--- frame whose swipe is a ring, so the client animates it). It takes the size
--- of the icon's frame texture.
---@param parent table
---@return table arc
function Skin.CreateArc(parent)
    local arc = CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")
    arc:EnableMouse(false)
    if arc.SetSwipeTexture then arc:SetSwipeTexture(MEDIA .. "TimeArc") end
    if arc.SetDrawEdge then arc:SetDrawEdge(false) end
    if arc.SetDrawBling then arc:SetDrawBling(false) end
    if arc.SetHideCountdownNumbers then arc:SetHideCountdownNumbers(true) end
    arc:Hide()
    return arc
end

--- Shows what is left of a duration in a color; `start` nil hides the arc.
---@param arc table made by Skin.CreateArc
---@param color number[]|nil
---@param start number|nil
---@param duration number|nil
function Skin.SetArc(arc, color, start, duration)
    if not start then
        if arc.start then
            arc.start = nil
            arc:Clear()
        end
        arc:Hide()
        return
    end
    if arc.SetSwipeColor then arc:SetSwipeColor(color[1], color[2], color[3], 1) end
    if arc.start ~= start or arc.duration ~= duration then
        arc.start, arc.duration = start, duration
        arc:SetCooldown(start, duration)
    end
    arc:Show()
end

--- Plain color texture with one color per skin (switches with Skin.Apply).
---@param tex table texture
---@param bronze number[] r, g, b, a
---@param nightColor number[] r, g, b, a
function Skin.Color(tex, bronze, nightColor)
    Skin.Hook(function(isNight) tex:SetColorTexture(unpack(isNight and nightColor or bronze)) end)
end
