-- Client/Combat.lua
-- The combat displays (pages Shocks and Maelstrom), each a frame of its own that the
-- player can switch on, move and show only in combat:
--
-- Shock bar: Earth, Flame and Frost Shock and Stormstrike (learned ones
-- only) as secure click buttons, round or square, in a row or a shallow arc,
-- in a style of its own (db.shockStyle). A cooldown swipe, red =
-- target out of range, blue = not enough mana, grey = not usable. It casts
-- only on a click - nothing is bound to a key and nothing runs by itself.
--
-- Maelstrom Weapon: stacks up to 5 as dots, arcs around the Lightning Bolt
-- icon, bar segments, a plain bar like the cast bar ("segments") or an arc
-- beside the character ("arc"); at 5 everything turns gold (or the color
-- the player chose) and glows.
-- Display only. In combat this client keeps auras secret: then its own aura
-- container fills the display (Client/AuraStacks.lua). On clients without
-- one the slots, all status bars, take a secret stack count unread, or the
-- Lightning Bolt cast time tells the stacks.
--
-- Look: the moonlight parts of the designer (tools/import_designer_atlas.py).
-- The shock bar wears them in the style "night", the Maelstrom forms with a
-- Lightning Bolt icon always.
--
-- Place: free on the screen, at the cast bar or at the player frame
-- (Client/Dock.lua, Core/Looks.lua); without that frame the free position is
-- used. Dragging a docked display keeps its distance to the dock.
--
-- The visibility runs through state drivers ("[combat] show; hide"), so
-- "only in combat" works without touching secure frames in combat.
local _, ns = ...

local CombatUI = {}
ns.CombatUI = CombatUI

local L = ns.L
local Combat = ns.Combat
local Looks = ns.Looks
local MEDIA = ns.Themes.MEDIA
local SIZE, GAP = 36, 6           -- shock buttons
local SHOCK_RADIUS = 130          -- shock bar as an arc: distance to the character
local GAP_ICON = 8                -- Maelstrom: space between icon and slots
local PIP, PIP_GAP = 12, 8        -- Maelstrom dots
local SEG_W, SEG_H, SEG_GAP = 20, 12, 3 -- Maelstrom bar segments (5 x 20 + 4 x 3 = 112)
local ICON = 30                   -- Lightning Bolt icon of the Maelstrom display
local RING_SIZE, ARC_SIZE = 64, 64 -- Maelstrom ring: frame, arcs (radius about 27)
local LIT = { 0.52, 0.87, 1.00 }  -- lit Maelstrom slot
local FULL = { 1.00, 0.82, 0.45 } -- all slots and the glow at full stacks; filled from db.maelstromColor
local EMPTY = { 0.13, 0.16, 0.24 } -- empty ring arc
local ARC_W, ARC_H = 64, 256       -- Maelstrom arc: frame of the MaelArc textures
local SEG_LINE = 2                -- plain Maelstrom bar: line between the segments
local BAR_W, BAR_H = 160, 14      -- plain Maelstrom bar, free; docked it takes the width of the dock
local RIM = { 0.78, 0.65, 0.45 }  -- gold rim of the Lightning Bolt icon
local WHITE = "Interface\\Buttons\\WHITE8X8"
local STATUS_BAR = "Interface\\TargetingFrame\\UI-StatusBar"

local shockBar, maelstrom, events
local shockButtons = {}
local shockCount = 0
local pending = false  -- secure changes wait for the end of the fight
local moving = false   -- move mode (settings window)
local maelstromID      -- buff ID found on this client (first match)
local stackViews = {}  -- form -> display the client itself fills (Client/AuraStacks.lua), false = none
local stackView        -- the one of the chosen form
local fullTextures = {} -- textures of those displays in the full color, with their alpha
local previewUntil     -- full stacks are shown until then (a color was chosen)
local PREVIEW = 3      -- seconds
local lastRead = { source = "-" } -- last Maelstrom read, for /totemruf info

--- True for "secret" client values (in combat), see Client/Init.lua.
local function Secret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end

--- Calls `fn(...)`; nil when it raised an error (e.g. secret auras).
local function Try(fn, ...)
    if not fn then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
    return nil
end

--- Puts the center of a display at a saved offset from the screen center, or
--- next to its dock plus the distance the player dragged it away.
---@param frame table
---@param pos { x: number, y: number } free position
---@param what string "shock" | "maelstrom"
---@param place string Looks.PLACES
---@param offset { x: number, y: number } distance to the docked spot
local function Place(frame, pos, what, place, offset)
    local rect = ns.Dock.Rect(place)
    frame.docked = rect ~= nil
    frame:ClearAllPoints()
    if rect then
        local x, y = Looks.DockCenter(what, place, rect, frame.width, frame.height, 0,
            place == "player" and ns.Dock.Rect("castbar") or nil)
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x + offset.x, y + offset.y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", pos.x, pos.y)
    end
end

--- SetSize that remembers the size for the docking math.
local function Resize(frame, width, height)
    frame.width, frame.height = width, height
    frame:SetSize(width, height)
end

--- Offset of a frame's center from the screen center.
local function Offset(frame)
    local cx, cy = frame:GetCenter()
    return { x = math.floor(cx - UIParent:GetWidth() / 2 + 0.5), y = math.floor(cy - UIParent:GetHeight() / 2 + 0.5) }
end

--- Shown / hidden / only in combat, through a state driver (out of combat).
local function Visibility(frame, enabled, combatOnly)
    UnregisterStateDriver(frame, "visibility")
    if not enabled then
        frame:Hide()
    elseif moving or not combatOnly then
        frame:Show()
    else
        RegisterStateDriver(frame, "visibility", "[combat] show; hide")
    end
end

--- Move mode: a gold, draggable cover with the name of the display.
local function Mover(frame, label, save)
    local m = CreateFrame("Frame", nil, frame)
    m:SetAllPoints()
    m:SetFrameLevel(frame:GetFrameLevel() + 20)
    local bg = m:CreateTexture(nil, "OVERLAY")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 0.82, 0.4, 0.3)
    m.label = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    m.label:SetPoint("BOTTOM", m, "TOP", 0, 4)
    m.label:SetText(label)
    m:EnableMouse(true)
    m:RegisterForDrag("LeftButton")
    local from
    m:SetScript("OnDragStart", function()
        from = Offset(frame)
        frame:StartMoving()
    end)
    m:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local to = Offset(frame)
        -- docked: the distance dragged, free: the new spot
        if frame.docked then save(nil, { x = to.x - (from or to).x, y = to.y - (from or to).y }) else save(to) end
        from = nil
    end)
    m:Hide()
    frame:SetMovable(true)
    frame.mover = m
end

-- Shock bar ------------------------------------------------------------------

--- Target in range of a spell: true / false, nil = unknown (no target, secret).
local function InRange(spell)
    if not UnitExists or not UnitExists("target") then return nil end
    if C_Spell and C_Spell.IsSpellInRange then
        local r = Try(C_Spell.IsSpellInRange, spell, "target")
        if Secret(r) then return nil end
        return r
    end
    if IsSpellInRange then
        local r = Try(IsSpellInRange, spell, "target")
        if Secret(r) or r == nil then return nil end
        return r == 1
    end
    return nil
end

local TINT = {
    ready = { 1, 1, 1 },
    range = { 1, 0.35, 0.35 },
    mana = { 0.45, 0.55, 1 },
    unusable = { 0.4, 0.4, 0.4 },
}

--- Cooldown and tint of every shown shock button.
function CombatUI.UpdateShocks()
    if not shockBar or not shockBar:IsShown() then return end
    for _, b in ipairs(shockButtons) do
        if b:IsShown() and b.spell then
            ns.Bar.ShowCooldown(b.cooldown, b.spell)
            local usable, noMana = ns.Bar.SpellUsable(b.spell)
            if Secret(usable) then usable = nil end
            if Secret(noMana) then noMana = nil end
            local tint = TINT[Combat.ShockState({ usable = usable, noMana = noMana, inRange = InRange(b.spell) })]
            b.round:SetVertexColor(tint[1], tint[2], tint[3])
            b.square:SetVertexColor(tint[1], tint[2], tint[3])
        end
    end
end

--- Round or square. Bronze and dark: the icon ring of the style or a 1 px
--- edge. Night (moonlight): rounded corners and a rim in the element color
--- of the spell. Native: an action slot or a minimap button. Mist: always
--- round, no frame. No plate behind: every button stands on its own.
local function ApplyShape()
    local style = ns.db.shockStyle
    local moon, native, mist = style == "night", style == "native", style == "mist"
    local round = mist or ns.db.shockShape == "round"
    local theme = ns.Themes.Styled(ns.Themes.Get("runes"), style, ns.db.plainDark)
    local icon = SIZE - 6
    if native or mist then icon = SIZE - 2 end
    for _, b in ipairs(shockButtons) do
        ns.Skin.IconShape(b.round, mist and "mist" or "round")
        b.round:SetSize(icon, icon)
        local frame = Looks.IsOpen(style) and icon * 56 / 42 or SIZE * 1.33
        b.frame:SetSize(frame, frame)
        b.slot:SetShown(native and not round)
        local swipe = (round and icon) or (native and SIZE) or SIZE - 6
        b.cooldown:SetSize(swipe, swipe)
        b.round:SetShown(round)
        b.frame:SetShown(round and not moon)
        b.frame:SetTexture(theme.textures.iconRing)
        b.roundRim:SetShown(round and moon)
        b.square:SetShown(not round)
        b.edge:SetShown(not round and not moon and not native)
        ns.Skin.IconShape(b.square, (moon and "rounded") or (native and "slot") or "square")
        b.rim:SetShown(not round and moon)
        local e = b.entry and ns.Elements.Get(b.entry.element)
        local c = e and e.glow or { 1, 1, 1 }
        b.rim:SetVertexColor(c[1], c[2], c[3], 1)
        b.roundRim:SetVertexColor(c[1], c[2], c[3], 1)
        if round then
            b.highlight:SetTexture(MEDIA .. "CircleMask")
        else
            b.highlight:SetTexture(moon and (MEDIA .. "TileSelect") or "Interface\\Buttons\\ButtonHilight-Square")
        end
        if b.cooldown.SetSwipeTexture then
            b.cooldown:SetSwipeTexture((round and MEDIA .. "CircleMask") or (native and MEDIA .. "SlotShape") or WHITE)
            b.cooldown:SetSwipeColor(0, 0, 0, 0.7)
        end
        if b.cooldown.SetUseCircularEdge then b.cooldown:SetUseCircularEdge(round) end
    end
end

--- One shock button (secure, casts its spell on a click).
local function ShockButton(i)
    local b = CreateFrame("Button", "TotemrufShock" .. i, shockBar, "SecureActionButtonTemplate")
    b:SetSize(SIZE, SIZE)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b.entry = Combat.SHOCKS[i]
    b.round = ns.RoundIcon(b:CreateTexture(nil, "ARTWORK"))
    b.round:SetPoint("CENTER")
    b.round:SetSize(SIZE - 6, SIZE - 6)
    b.frame = b:CreateTexture(nil, "OVERLAY")
    b.frame:SetPoint("CENTER")
    b.frame:SetSize(SIZE * 1.33, SIZE * 1.33)
    b.roundRim = b:CreateTexture(nil, "OVERLAY")
    b.roundRim:SetTexture(MEDIA .. "RoundRim")
    b.roundRim:SetPoint("CENTER")
    b.roundRim:SetSize(SIZE - 6, SIZE - 6)
    b.square = ns.Skin.MaskedIcon(b:CreateTexture(nil, "ARTWORK"), b, SIZE)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -1, 1)
    b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.edge:SetColorTexture(0, 0, 0, 1)
    b.rim = b:CreateTexture(nil, "OVERLAY")
    b.rim:SetTexture(MEDIA .. "TileRim")
    b.rim:SetAllPoints()
    -- native: frame of an action slot, three units wider than the icon
    b.slot = b:CreateTexture(nil, "OVERLAY")
    b.slot:SetTexture(MEDIA .. "SlotFrame")
    b.slot:SetPoint("CENTER")
    b.slot:SetSize(SIZE * 46 / 40, SIZE * 46 / 40)
    b.highlight = b:CreateTexture(nil, "HIGHLIGHT")
    b.highlight:SetAllPoints()
    b.highlight:SetBlendMode("ADD")
    b.highlight:SetAlpha(0.35)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetPoint("CENTER")
    b.cooldown:SetSize(SIZE - 6, SIZE - 6)
    -- remaining seconds in the middle of the swipe (designer draft: "4")
    if b.cooldown.SetHideCountdownNumbers then b.cooldown:SetHideCountdownNumbers(false) end
    b:HookScript("OnEnter", function(self)
        if not self.spellID or not ns.db.showTooltips then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetSpellByID(self.spellID)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function CreateShockBar()
    shockBar = CreateFrame("Frame", "TotemrufShockBar", UIParent, "SecureHandlerStateTemplate")
    shockBar:SetFrameStrata("MEDIUM")
    shockBar:SetClampedToScreen(true)
    shockBar:SetSize(SIZE, SIZE)
    shockBar:Hide()
    for i in ipairs(Combat.SHOCKS) do shockButtons[i] = ShockButton(i) end
    Mover(shockBar, L.SECTION_SHOCKS, function(pos, moved)
        if not pos then
            local o = ns.db.shockDockOffset
            ns.db.shockDockOffset = { x = o.x + moved.x, y = o.y + moved.y }
        elseif ns.db.shockForm == "arc" then
            ns.db.shockArcPosition = pos
        else
            ns.db.shockPosition = pos
        end
    end)
    local sum = 0
    shockBar:SetScript("OnUpdate", function(_, elapsed)
        sum = sum + (elapsed or 0)
        if sum < 0.1 then return end
        sum = 0
        CombatUI.UpdateShocks()
    end)
end

--- Spells, layout, position and visibility of the shock bar (out of combat).
local function ApplyShocks()
    if not shockBar then
        if not ns.db.shockBar then return end
        CreateShockBar()
    end
    local learned = ns.SpellBook.LearnedNames()
    shockCount = 0
    local shown = {}
    for i, entry in ipairs(Combat.SHOCKS) do
        local b = shockButtons[i]
        local name = ns.SpellBook.GetSpellName(entry.spellID)
        if name and learned[name] then
            shockCount = shockCount + 1
            -- the plain name casts the highest learned rank
            b:SetAttribute("type", "spell")
            b:SetAttribute("spell", name)
            b.spell, b.spellID = name, entry.spellID
            local icon = ns.ResolveIcon(entry.spellID)
            b.round:SetTexture(icon)
            b.square:SetTexture(icon)
            shown[shockCount] = b
            b:Show()
        else
            b:SetAttribute("type", nil)
            b:SetAttribute("spell", nil)
            b.spell, b.spellID = nil, nil
            b:Hide()
        end
    end
    if ns.db.shockForm == "arc" then
        -- a shallow arc below the character
        local points, w, h = ns.Geometry.ArcPoints(shockCount, SIZE + GAP + 4, SHOCK_RADIUS, "down")
        for i, b in ipairs(shown) do
            b:ClearAllPoints()
            b:SetPoint("CENTER", shockBar, "CENTER", points[i].x, points[i].y)
        end
        Resize(shockBar, w + SIZE, h + SIZE)
    else
        for i, b in ipairs(shown) do
            b:ClearAllPoints()
            b:SetPoint("LEFT", shockBar, "LEFT", (i - 1) * (SIZE + GAP), 0)
        end
        Resize(shockBar, math.max(1, shockCount) * (SIZE + GAP) - GAP, SIZE)
    end
    ApplyShape()
    Place(shockBar, ns.db.shockForm == "arc" and ns.db.shockArcPosition or ns.db.shockPosition,
        "shock", ns.db.shockPlace, ns.db.shockDockOffset)
    Visibility(shockBar, ns.db.shockBar and shockCount > 0, ns.db.shockCombatOnly)
end

-- Maelstrom Weapon -------------------------------------------------------------

local boltBase -- Lightning Bolt cast time without stacks (learned out of combat)

--- Lightning Bolt (highest learned rank): cast time in ms and spell ID;
--- nil where the client hides it.
local function BoltCast()
    if not (C_Spell and C_Spell.GetSpellInfo) then return nil end
    local name = ns.SpellBook.GetSpellName(Combat.LIGHTNING_BOLT)
    local info = Try(C_Spell.GetSpellInfo, name or Combat.LIGHTNING_BOLT)
    if not info or Secret(info.castTime) then return nil end
    return info.castTime, (not Secret(info.spellID)) and info.spellID or nil
end

--- Blizzard's own glow on Lightning Bolt (Maelstrom full); nil = unknown.
local function BoltGlows(spellID)
    if not spellID then return nil end
    local check = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
    local glows = Try(check, spellID)
    if Secret(glows) then return nil end
    return glows
end

--- Spell IDs the buff may have: the known ones and the one seen here.
local function MaelstromIDs()
    local ids = { unpack(Combat.MAELSTROM_SPELLS) }
    if ns.db.maelstromSpell > 0 then ids[#ids + 1] = ns.db.maelstromSpell end
    return ids
end

--- Remembers the ID of the buff on this client, also for the next session:
--- the client's own display needs it, and in combat it cannot be learned.
local function LearnID(id)
    maelstromID = id
    if ns.db.maelstromSpell == id then return end
    ns.db.maelstromSpell = id
    for _, view in pairs(stackViews) do
        if view then view.SetIDs(MaelstromIDs()) end
    end
end

--- Stack count of an aura; a secret count is passed on untouched (it may
--- not even be tested for nil).
local function Applications(aura)
    local n = aura.applications
    if Secret(n) then return n end
    return n or 0
end

--- Current stacks (a number, or a secret number in combat) and whether
--- they are known at all.
---@return any stacks
---@return boolean known
local function ReadStacks()
    local byID = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not ns.AurasSecret() then
        for _, id in ipairs(maelstromID and { maelstromID } or MaelstromIDs()) do
            local aura = Try(byID, id)
            if aura then
                LearnID(id)
                lastRead.source = "id"
                return Applications(aura), true
            end
        end
        -- other IDs on this client: find the buff by its name
        for i = 1, 40 do
            local aura = C_UnitAuras and Try(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not aura then break end
            if not Secret(aura.name) and Combat.IsMaelstromName(aura.name) then
                if not Secret(aura.spellId) then LearnID(aura.spellId) end
                lastRead.source = "name"
                return Applications(aura), true
            end
        end
        lastRead.source = "none"
        return 0, true
    end
    -- secret auras: some clients still answer for single spells
    if maelstromID and byID then
        local ok, aura = pcall(byID, maelstromID)
        lastRead.source = ok and "secret id" or "secret blocked"
        if ok and aura then return Applications(aura), true end
        if ok then return 0, true end
    end
    -- the cast time of Lightning Bolt tells the stacks
    local cast, boltID = BoltCast()
    local fromCast = Combat.StacksFromCastTime(cast, boltBase)
    if fromCast then
        lastRead.source = "cast time"
        return fromCast, true
    end
    local glows = BoltGlows(boltID)
    lastRead.source = "glow " .. tostring(glows)
    if glows then return Combat.MAELSTROM_MAX, true end
    return 0, false
end

--- Reads the stacks; while the aura is readable it also learns the plain
--- Lightning Bolt cast time, which tells the stacks in combat.
---@return any stacks
---@return boolean known
local function ReadAndLearn()
    local stacks, known = ReadStacks()
    if not Secret(stacks) then stacks = Combat.ClampStacks(stacks) end
    if known and not Secret(stacks) and (lastRead.source == "id" or lastRead.source == "name" or lastRead.source == "none") then
        boltBase = Combat.BaseCastTime(BoltCast(), stacks) or boltBase
    end
    return stacks, known
end

--- Stacks onto every slot and the glow (status bars take secret values).
--- While auras are secret the client fills its own display instead.
function CombatUI.UpdateMaelstrom()
    if not maelstrom or not maelstrom:IsShown() then return end
    local preview = previewUntil and not InCombatLockdown()
    local byClient = stackView and not moving and not preview and ns.AurasSecret()
    if stackView then stackView.Show(byClient) end
    if byClient then
        lastRead.source, lastRead.stacks, lastRead.known = "client", "secret", true
        for _, slot in ipairs(maelstrom.slots) do
            slot.lit:SetValue(0)
            slot.full:SetValue(0)
        end
        maelstrom.glow:SetValue(0)
        maelstrom:SetAlpha(1)
        return
    end
    local stacks, known = ReadAndLearn()
    lastRead.stacks, lastRead.known = Secret(stacks) and "secret" or stacks, known
    if moving then stacks, known = 3, true end -- a readable preview while moving
    if preview then stacks, known = Combat.MAELSTROM_MAX, true end
    for _, slot in ipairs(maelstrom.slots) do
        slot.lit:SetValue(stacks)
        slot.full:SetValue(stacks)
    end
    maelstrom.glow:SetValue(stacks)
    maelstrom:SetAlpha(known and 1 or 0.45)
end

--- A status bar of a slot; `min..max` decides when it is full.
local function Fill(parent, min, max, color)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetAllPoints()
    bar:SetStatusBarTexture(WHITE)
    bar:SetStatusBarColor(color[1], color[2], color[3], 1)
    bar:SetMinMaxValues(min, max)
    bar:SetValue(0)
    return bar
end

--- One stack slot: an empty background, the blue fill (lit from stack i)
--- and the gold (FULL) fill on top (lit only at full stacks). Both fills are
--- status bars, so a secret stack count lights them without being read.
local function Slot(parent, i)
    local slot = CreateFrame("Frame", nil, parent)
    slot.bg = slot:CreateTexture(nil, "BACKGROUND")
    slot.bg:SetAllPoints()
    slot.lit = Fill(slot, i - 1, i, LIT)
    slot.full = Fill(slot, Combat.MAELSTROM_MAX - 1, Combat.MAELSTROM_MAX, FULL)
    slot.full:SetFrameLevel(slot.lit:GetFrameLevel() + 1)
    return slot
end

local function CreateMaelstrom()
    maelstrom = CreateFrame("Frame", "TotemrufMaelstrom", UIParent, "SecureHandlerStateTemplate")
    maelstrom:SetFrameStrata("MEDIUM")
    maelstrom:SetClampedToScreen(true)
    maelstrom:Hide()
    -- Lightning Bolt: square with rounded corners (dots, bar) or round (ring)
    -- an empty frame holds the place of the square icon; the masked texture hangs around it
    maelstrom.slot = CreateFrame("Frame", nil, maelstrom)
    maelstrom.slot:SetSize(ICON, ICON)
    maelstrom.square = ns.Skin.MaskedIcon(maelstrom:CreateTexture(nil, "ARTWORK"), maelstrom.slot, ICON)
    ns.Skin.IconShape(maelstrom.square, "rounded")
    maelstrom.rim = maelstrom:CreateTexture(nil, "ARTWORK", nil, 3)
    maelstrom.rim:SetTexture(MEDIA .. "TileRim")
    maelstrom.rim:SetAllPoints(maelstrom.slot)
    maelstrom.round = ns.RoundIcon(maelstrom:CreateTexture(nil, "ARTWORK"))
    maelstrom.round:SetSize(ICON, ICON)
    maelstrom.roundRim = maelstrom:CreateTexture(nil, "ARTWORK", nil, 3)
    maelstrom.roundRim:SetTexture(MEDIA .. "RoundRim")
    maelstrom.roundRim:SetSize(ICON, ICON)
    for _, t in ipairs({ maelstrom.rim, maelstrom.roundRim }) do t:SetVertexColor(RIM[1], RIM[2], RIM[3], 1) end
    -- glow around the icon at full stacks: a status bar that only fills at MAX
    maelstrom.glow = Fill(maelstrom, Combat.MAELSTROM_MAX - 1, Combat.MAELSTROM_MAX, FULL)
    maelstrom.glow:ClearAllPoints()
    maelstrom.glow:SetSize(ICON * 1.9, ICON * 1.9)
    maelstrom.glow:SetFrameLevel(maelstrom:GetFrameLevel())
    maelstrom.slots = {}
    for i = 1, Combat.MAELSTROM_MAX do maelstrom.slots[i] = Slot(maelstrom, i) end
    -- "segments": black frame and dark ground like the cast bar; "arc": the
    -- dark bed of the five segments
    maelstrom.border = maelstrom:CreateTexture(nil, "BACKGROUND", nil, -2)
    maelstrom.border:SetAllPoints()
    maelstrom.border:SetColorTexture(0.04, 0.04, 0.045, 1)
    maelstrom.back = maelstrom:CreateTexture(nil, "BACKGROUND", nil, -1)
    maelstrom.back:SetAllPoints()
    maelstrom.back:SetTexture(MEDIA .. "MaelArcBack")
    Mover(maelstrom, L.SECTION_MAELSTROM, function(pos, moved)
        if not pos then
            local o = ns.db.maelstromDockOffset
            ns.db.maelstromDockOffset = { x = o.x + moved.x, y = o.y + moved.y }
        elseif ns.db.maelstromForm == "arc" then
            ns.db.maelstromArcPosition = pos
        else
            ns.db.maelstromPosition = pos
        end
    end)
    local sum = 0
    maelstrom:SetScript("OnUpdate", function(_, elapsed)
        sum = sum + (elapsed or 0)
        if sum < 0.1 then return end
        sum = 0
        CombatUI.UpdateMaelstrom()
    end)
end

--- Textures of every slot for a form: empty + lit part.
local SLOT_LOOK = {
    dots = { empty = "PipEmpty", lit = "Pip" },
    bar = { empty = "SegmentEmpty", lit = "Segment" },
}

--- The forms without a Lightning Bolt icon: "segments" (a bar like the cast
--- bar; docked as wide as its dock) and "arc" (beside the character).
local function LayoutPlain(m, form)
    local glow = m.glow
    glow:SetStatusBarColor(FULL[1], FULL[2], FULL[3], 0.8)
    if form == "arc" then
        Resize(m, ARC_W, ARC_H)
        glow:SetStatusBarTexture(MEDIA .. "MaelArcGlow")
        glow:SetAllPoints(m)
    else
        local rect = ns.Dock.Rect(Looks.MaelstromPlace(ns.db))
        Resize(m, rect and math.max(60, rect.right - rect.left) or BAR_W, BAR_H)
        glow:SetStatusBarTexture(MEDIA .. "BarGlow")
        -- the light of BarGlow starts 12 / 18 px inside its edge (256 x 64)
        glow:SetPoint("CENTER")
        glow:SetSize(m.width * 256 / 232 + 4, (BAR_H + 2) * 64 / 28)
    end
    glow:GetStatusBarTexture():SetBlendMode("ADD")
    local inner = m.width - 4
    local width = (inner - SEG_LINE * (Combat.MAELSTROM_MAX - 1)) / Combat.MAELSTROM_MAX
    for i, slot in ipairs(m.slots) do
        slot:ClearAllPoints()
        if form == "arc" then
            local piece = MEDIA .. "MaelArc" .. i
            slot:SetAllPoints(m)
            slot.bg:SetTexture(nil)
            slot.lit:SetStatusBarTexture(piece)
            slot.full:SetStatusBarTexture(piece)
        else
            slot:SetSize(width, BAR_H - 4)
            slot:SetPoint("LEFT", m, "LEFT", 2 + (i - 1) * (width + SEG_LINE), 0)
            slot.bg:SetTexture(WHITE)
            slot.bg:SetVertexColor(0.11, 0.11, 0.12, 1)
            slot.lit:SetStatusBarTexture(STATUS_BAR)
            slot.full:SetStatusBarTexture(STATUS_BAR)
        end
        slot.lit:SetStatusBarColor(LIT[1], LIT[2], LIT[3], 1)
        slot.full:SetStatusBarColor(FULL[1], FULL[2], FULL[3], 1)
    end
end

--- Lays out the chosen form (designer draft "Mondlicht", without plates):
--- "dots"  Lightning Bolt and five dots,
--- "ring"  five arcs around the round Lightning Bolt,
--- "bar"   Lightning Bolt and five bar segments.
local function LayoutMaelstrom(form)
    local m = maelstrom
    local ring = form == "ring"
    local icon = form ~= "segments" and form ~= "arc"
    m.border:SetShown(form == "segments")
    m.back:SetShown(form == "arc")
    for _, t in ipairs({ m.square, m.rim }) do t:SetShown(icon and not ring) end
    m.round:SetShown(ring)
    m.roundRim:SetShown(ring)
    m.slot:ClearAllPoints()
    m.round:ClearAllPoints()
    m.roundRim:ClearAllPoints()
    m.glow:ClearAllPoints()
    if not icon then return LayoutPlain(m, form) end
    m.glow:SetSize(ICON * 1.9, ICON * 1.9)
    m.glow:SetStatusBarTexture(MEDIA .. (ring and "RoundGlow" or "TileGlow"))
    m.glow:GetStatusBarTexture():SetBlendMode("ADD")
    m.glow:SetStatusBarColor(FULL[1], FULL[2], FULL[3], 0.8)
    if ring then
        Resize(m, RING_SIZE, RING_SIZE)
        m.round:SetPoint("CENTER")
        m.roundRim:SetPoint("CENTER")
        m.glow:SetPoint("CENTER")
        for i, slot in ipairs(m.slots) do
            local arc = MEDIA .. "Arc" .. i
            slot:ClearAllPoints()
            slot:SetPoint("CENTER")
            slot:SetSize(ARC_SIZE, ARC_SIZE)
            slot.bg:SetTexture(arc)
            slot.bg:SetVertexColor(EMPTY[1], EMPTY[2], EMPTY[3], 1)
            slot.lit:SetStatusBarTexture(arc)
            slot.full:SetStatusBarTexture(arc)
        end
    else
        local look = SLOT_LOOK[form] or SLOT_LOOK.dots
        local w, h, gap = PIP, PIP, PIP_GAP
        if form == "bar" then w, h, gap = SEG_W, SEG_H, SEG_GAP end
        local length = Combat.MAELSTROM_MAX * (w + gap) - gap
        Resize(m, ICON + GAP_ICON + length, ICON)
        m.slot:SetPoint("LEFT", m, "LEFT", 0, 0)
        m.glow:SetPoint("CENTER", m.slot, "CENTER")
        for i, slot in ipairs(m.slots) do
            slot:ClearAllPoints()
            slot:SetSize(w, h)
            slot:SetPoint("LEFT", m, "LEFT", ICON + GAP_ICON + (i - 1) * (w + gap), 0)
            slot.bg:SetTexture(MEDIA .. look.empty)
            slot.bg:SetVertexColor(1, 1, 1, 1)
            slot.lit:SetStatusBarTexture(MEDIA .. look.lit)
            slot.full:SetStatusBarTexture(MEDIA .. look.lit)
        end
    end
    for _, slot in ipairs(m.slots) do
        slot.lit:SetStatusBarColor(LIT[1], LIT[2], LIT[3], 1)
        slot.full:SetStatusBarColor(FULL[1], FULL[2], FULL[3], 1)
    end
end

--- What stack `i` adds to the client's display of a form: its slot in blue;
--- the last one replaces them by every slot in gold and the glow. The
--- textures hang on the plain slots, so they follow every size.
local function DrawStack(form, i, canvas)
    local function Piece(k, color)
        local t = canvas:CreateTexture(nil, "ARTWORK")
        local look = SLOT_LOOK[form]
        t:SetAllPoints(maelstrom.slots[k])
        t:SetTexture(form == "ring" and MEDIA .. "Arc" .. k or form == "arc" and MEDIA .. "MaelArc" .. k
            or look and MEDIA .. look.lit or STATUS_BAR)
        t:SetVertexColor(color[1], color[2], color[3], 1)
        if color == FULL then fullTextures[#fullTextures + 1] = { t, 1 } end
    end
    if i < Combat.MAELSTROM_MAX then return Piece(i, LIT) end
    for k = 1, i do Piece(k, FULL) end
    local glow = canvas:CreateTexture(nil, "BACKGROUND")
    glow:SetAllPoints(maelstrom.glow)
    glow:SetTexture(MEDIA .. (form == "ring" and "RoundGlow" or form == "arc" and "MaelArcGlow"
        or form == "segments" and "BarGlow" or "TileGlow"))
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(FULL[1], FULL[2], FULL[3], 0.8)
    fullTextures[#fullTextures + 1] = { glow, 0.8 }
end

--- The client's own display for a form: made once, only the chosen one runs.
local function UseStackView(form)
    if stackViews[form] == nil then
        stackViews[form] = ns.AuraStacks.Create(maelstrom, MaelstromIDs(), Combat.MAELSTROM_MAX, function(i, canvas)
            DrawStack(form, i, canvas)
        end) or false
    end
    for key, view in pairs(stackViews) do
        if view then view.SetEnabled(key == form and ns.db.maelstrom) end
    end
    stackView = stackViews[form] or nil
end

--- The color at full stacks onto the plain and the client's own displays.
local function ApplyFullColor()
    local r, g, b = Combat.ColorRGB(ns.db.maelstromColor)
    FULL[1], FULL[2], FULL[3] = r, g, b
    if not maelstrom then return end
    for _, slot in ipairs(maelstrom.slots) do slot.full:SetStatusBarColor(r, g, b, 1) end
    maelstrom.glow:SetStatusBarColor(r, g, b, 0.8)
    for _, t in ipairs(fullTextures) do t[1]:SetVertexColor(r, g, b, t[2]) end
end

--- Form, position and visibility of the Maelstrom display (out of combat).
--- Its look comes with the form, whatever the style.
local function ApplyMaelstrom()
    if not maelstrom then
        if not ns.db.maelstrom then return end
        CreateMaelstrom()
    end
    local icon = ns.ResolveIcon(Combat.LIGHTNING_BOLT)
    maelstrom.square:SetTexture(icon)
    maelstrom.round:SetTexture(icon)
    LayoutMaelstrom(ns.db.maelstromForm)
    UseStackView(ns.db.maelstromForm)
    ApplyFullColor()
    Place(maelstrom, ns.db.maelstromForm == "arc" and ns.db.maelstromArcPosition or ns.db.maelstromPosition,
        "maelstrom", Looks.MaelstromPlace(ns.db), ns.db.maelstromDockOffset)
    Visibility(maelstrom, ns.db.maelstrom, ns.db.maelstromCombatOnly)
    CombatUI.UpdateMaelstrom()
end

-- Public -------------------------------------------------------------------------

--- Applies every combat display setting. In combat the change waits for
--- the end of the fight.
---@return boolean ok false in combat (applied after the fight)
function CombatUI.Apply()
    if InCombatLockdown() then
        pending = true
        return false
    end
    pending = false
    ApplyShocks()
    ApplyMaelstrom()
    return true
end

--- The chosen color at full stacks, with a short preview on the display.
--- In combat it waits for the end of the fight.
---@return boolean ok false in combat
function CombatUI.ApplyColor()
    if InCombatLockdown() then
        pending = true
        return false
    end
    ApplyFullColor()
    if maelstrom and ns.db.maelstrom then
        previewUntil = GetTime() + PREVIEW
        Visibility(maelstrom, true, false)
        CombatUI.UpdateMaelstrom()
    end
    return true
end

--- Ends the preview of the color; the display is shown as set again.
local function EndPreview()
    if not previewUntil or GetTime() < previewUntil or InCombatLockdown() then return end
    previewUntil = nil
    Visibility(maelstrom, ns.db.maelstrom, ns.db.maelstromCombatOnly)
    CombatUI.UpdateMaelstrom()
end

--- Look only (shape, style): allowed in combat.
function CombatUI.ApplyLook()
    if shockBar then ApplyShape() end
end

--- Move mode: both enabled displays show with a draggable cover (out of combat).
---@param on boolean
---@return boolean ok
function CombatUI.SetMoving(on)
    if InCombatLockdown() then return false end
    moving = on and true or false
    CombatUI.Apply()
    for _, frame in ipairs({ shockBar, maelstrom }) do
        if frame then frame.mover:SetShown(moving and frame:IsShown()) end
    end
    return true
end

--- True while the displays can be dragged.
function CombatUI.IsMoving() return moving end

--- Room the Maelstrom display takes below the player's bars (0 = not there),
--- so that a docked compact bar starts below it.
---@return number
function CombatUI.DockedHeight()
    if not ns.db.maelstrom or Looks.MaelstromPlace(ns.db) ~= "player" then return 0 end
    return (maelstrom and maelstrom.height or BAR_H) + 6
end

--- Puts a display back to its default spots (out of combat).
---@param what string "shock" | "maelstrom"
---@return boolean ok
function CombatUI.ResetPosition(what)
    if InCombatLockdown() then return false end
    local shock = what == "shock"
    ns.db[what .. "Position"] = Combat.ClampPosition(nil,
        shock and Combat.DEFAULT_SHOCK_POSITION or Combat.DEFAULT_MAELSTROM_POSITION)
    ns.db[what .. "ArcPosition"] = Combat.ClampPosition(nil,
        shock and Looks.DEFAULT_SHOCK_ARC_POSITION or Looks.DEFAULT_MAELSTROM_ARC_POSITION)
    ns.db[what .. "DockOffset"] = { x = 0, y = 0 }
    return CombatUI.Apply()
end

--- One line about the Maelstrom display for /totemruf info: setting,
--- buff ID, how the last read went, and every Maelstrom-like buff on the
--- player right now (name, ID, stacks; out of combat only).
---@return string
function CombatUI.Report()
    local buffs = {}
    if not ns.AurasSecret() and C_UnitAuras then
        for i = 1, 40 do
            local aura = Try(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not aura then break end
            if not Secret(aura.name) and Combat.IsMaelstromName(aura.name) then
                buffs[#buffs + 1] = ("%s #%s x%s"):format(aura.name, tostring(aura.spellId), tostring(aura.applications))
            end
        end
    end
    local cast, boltID = BoltCast()
    return ("%s, shown %s, id %s, client display %s, read %s, stacks %s, known %s, secret auras %s, bolt %s ms (base %s, glow %s), buffs: %s"):format(
        ns.db.maelstrom and "on" or "off", tostring(maelstrom and maelstrom:IsShown()),
        tostring(maelstromID or ns.db.maelstromSpell), ns.AuraStacks.status,
        tostring(lastRead.source), tostring(lastRead.stacks), tostring(lastRead.known),
        ns.AurasSecret() and "yes" or "no", tostring(cast), tostring(boltBase and math.floor(boltBase + 0.5)),
        tostring(BoltGlows(boltID)), #buffs > 0 and table.concat(buffs, "; ") or "none")
end

--- Number of learned shocks on the bar.
function CombatUI.ShockCount() return shockCount end

-- learned spells change the buttons; changes made in combat follow afterwards
events = CreateFrame("Frame")
events:RegisterEvent("SPELLS_CHANGED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if not ns.ready or ns.inactive then return end
    if event == "SPELLS_CHANGED" or pending then CombatUI.Apply() end
end)
-- a hidden display ("only in combat") still learns the cast time out of combat
local learnWait = 0
events:SetScript("OnUpdate", function(_, elapsed)
    learnWait = learnWait + (elapsed or 0)
    if learnWait < 1 then return end
    learnWait = 0
    EndPreview()
    if ns.ready and not ns.inactive and ns.db.maelstrom and not InCombatLockdown()
        and not (maelstrom and maelstrom:IsShown()) then
        ReadAndLearn()
    end
end)
