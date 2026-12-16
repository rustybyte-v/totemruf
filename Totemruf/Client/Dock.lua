-- Client/Dock.lua
-- Where the game's own player frame and cast bar are, so that displays can sit
-- next to them ("Place" of compact bar, shock bar and Maelstrom display).
--
-- Totemruf only READS their position and places its frames relative to the
-- screen. It never anchors to them: a secure frame anchored to a Blizzard
-- frame would lock that frame in combat for every other addon. The watcher
-- looks twice a second, out of combat, whether a dock has moved (edit mode,
-- other addons) and lets the displays follow.
local _, ns = ...

local Dock = {}
ns.Dock = Dock

local function Secret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end

--- Rectangle of a frame in screen units (UIParent); nil when unknown.
---@return TotemrufRect|nil
local function FrameRect(frame)
    if type(frame) ~= "table" or not frame.GetRect then return nil end
    local ok, left, bottom, width, height = pcall(frame.GetRect, frame)
    if not ok or Secret(left) or Secret(bottom) or Secret(width) or Secret(height) then return nil end
    if not (left and bottom and width and height) or width <= 0 or height <= 0 then return nil end
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return { left = left * k, right = (left + width) * k, bottom = bottom * k, top = (bottom + height) * k }
end

--- Value at a path of fields; nil as soon as one is missing.
local function Path(root, ...)
    for i = 1, select("#", ...) do
        if type(root) ~= "table" then return nil end
        root = root[(select(i, ...))]
    end
    return root
end

--- Smallest rectangle around two (either may be nil).
local function Union(a, b)
    if not a or not b then return a or b end
    return { left = math.min(a.left, b.left), right = math.max(a.right, b.right),
        bottom = math.min(a.bottom, b.bottom), top = math.max(a.top, b.top) }
end

--- Health and mana bar of the player frame.
local function PlayerBars()
    local main = Path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain")
    local mana = FrameRect(Path(main, "ManaBarArea", "ManaBar") or PlayerFrameManaBar or Path(PlayerFrame, "manabar"))
    local health = FrameRect(Path(main, "HealthBarsContainer") or PlayerFrameHealthBar or Path(PlayerFrame, "healthbar"))
    return Union(mana, health) or FrameRect(PlayerFrame)
end

local SWING_REACH = 60 -- a swing timer this close to the cast bar belongs to it

--- The cast bar together with the swing timer bars right above or below it.
local function CastBar()
    local rect = FrameRect(PlayerCastingBarFrame or CastingBarFrame)
    local swings = { FrameRect(SwingTimerMainHandFrame) }
    if SwingTimerOffHandFrame and SwingTimerOffHandFrame:IsShown() then
        swings[#swings + 1] = FrameRect(SwingTimerOffHandFrame)
    end
    for _, s in ipairs(swings) do
        if not rect then
            rect = s
        elseif math.abs((s.left + s.right) - (rect.left + rect.right)) / 2 < SWING_REACH
            and s.top > rect.bottom - SWING_REACH and s.bottom < rect.top + SWING_REACH then
            rect = Union(rect, s)
        end
    end
    return rect
end

--- Rectangle of a dock; nil when the client has no such frame (then the
--- display keeps its free position).
---@param place string "castbar" | "player"
---@return TotemrufRect|nil
function Dock.Rect(place)
    if place == "castbar" then return CastBar() end
    if place == "player" then return PlayerBars() end
    return nil
end

--- Places of the displays that are switched on and docked.
local function Used()
    local db, used = ns.db, {}
    if db.shockBar then used[db.shockPlace] = true end
    if used.player then used.castbar = true end -- the shocks make way for the cast bar
    if db.maelstrom then used[ns.Looks.MaelstromPlace(db)] = true end
    if ns.Ring.GetMode() == "bar" then used[ns.Looks.BarPlace(db)] = true end
    return used
end

local lastSeen = ""
--- Re-places docked displays when a dock moved (out of combat).
local function Follow()
    if not ns.ready or ns.inactive or InCombatLockdown() then return end
    if ns.CombatUI.IsMoving() or ns.Ring.IsEditing() then return end
    local used, seen = Used(), ""
    for _, place in ipairs({ "castbar", "player" }) do
        local r = used[place] and Dock.Rect(place)
        if r then seen = seen .. ("%s %.0f %.0f %.0f %.0f;"):format(place, r.left, r.right, r.bottom, r.top) end
    end
    if seen == lastSeen then return end
    lastSeen = seen
    if seen == "" then return end
    ns.CombatUI.Apply()
    ns.Ring.ApplyPosition(ns.db)
end

local watcher, wait = CreateFrame("Frame"), 0
watcher:SetScript("OnUpdate", function(_, elapsed)
    wait = wait + (elapsed or 0)
    if wait < 0.5 then return end
    wait = 0
    Follow()
end)
