-- Client/Range.lua
-- Reach of the standing totems for the display: remembers where each totem
-- was placed and asks Core/Range.lua every 0.2 s whether the player is still
-- within its reach. Only reads positions and auras; never casts anything.
local _, ns = ...

local TotemRange = {}
ns.TotemRange = TotemRange

local placed = {}  -- element key -> { start, x, y, map }
local status = {}  -- element key -> "near" | "far" | nil
local detail = {}  -- element key -> short text for /totemruf info

--- True for "secret" client values (in combat), see Client/Init.lua.
local function Secret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end

--- Player position on the map, or nil where the client hides it.
local function Position()
    if not UnitPosition then return nil end
    -- protected: the client may refuse positions (secret) instead of returning nil
    local ok, y, x, _, map = pcall(UnitPosition, "player")
    if not ok or not x or not y or Secret(x) or Secret(y) or Secret(map) then return nil end
    return { x = x, y = y, map = map }
end

--- True when the client keeps auras secret right now (e.g. in combat):
--- reading them would raise an error, so the buff counts as unknown.
local function AurasSecret()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok, secret = pcall(C_Secrets.ShouldAurasBeSecret)
        if ok and secret then return true end
    end
    return false
end
ns.AurasSecret = AurasSecret -- also used by the Maelstrom display (Client/Combat.lua)

--- True / false: a buff with this icon is on the player; nil = not readable.
local function HasBuffIcon(icon)
    if not icon or Secret(icon) or AurasSecret() then return nil end
    for i = 1, 40 do
        local auraIcon
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            -- protected: secret auras raise "cannot be accessed when secret"
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok then return nil end
            if not aura then return false end
            auraIcon = aura.icon
        elseif UnitBuff then
            local ok, name, texture = pcall(UnitBuff, "player", i)
            if not ok then return nil end
            if not name then return false end
            auraIcon = texture
        else
            return nil
        end
        if Secret(auraIcon) then return nil end
        if auraIcon == icon then return true end
    end
    return false
end

--- Catalog slot of a standing totem (by its base name), for key and icon.
local function SlotOf(elementKey, name)
    local base = ns.Timers.BaseName(name)
    for _, slot in ipairs((ns.catalogByElement or {})[elementKey] or {}) do
        if slot.name == base then return slot end
    end
end

--- Re-judges every standing totem (called every 0.2 s while shown).
function TotemRange.Update()
    local active = ns.ActiveTotems and ns.ActiveTotems() or {}
    local here = Position()
    for _, element in ipairs(ns.Elements.list) do
        local key = element.key
        local a = active[key]
        if not a then
            placed[key], status[key], detail[key] = nil, nil, nil
        else
            local p = placed[key]
            if not p or p.start ~= a.start then
                -- a new totem: it stands where the player is now
                p = { start = a.start }
                if here then p.x, p.y, p.map = here.x, here.y, here.map end
                placed[key] = p
            end
            local slot = SlotOf(key, a.name)
            local totemKey = slot and slot.key
            local spot = p.x and p or nil
            local buff = totemKey and ns.Range.BUFF[totemKey] and HasBuffIcon(slot.icon or a.icon) or nil
            status[key] = ns.Range.Status(totemKey, spot, here, buff)
            local d = spot and here and spot.map == here.map and ns.Range.Distance(spot.x, spot.y, here.x, here.y)
            detail[key] = (totemKey or "?") .. " " .. (status[key] or "unknown")
                .. (d and (" " .. math.floor(d + 0.5) .. " yd") or "")
                .. (buff ~= nil and (" buff " .. tostring(buff)) or "")
        end
    end
end

--- True when the player is too far from the standing totem of this element
--- (and the option "grey when too far" is on).
---@param elementKey string
---@return boolean
function TotemRange.IsFar(elementKey)
    return ns.db and ns.db.rangeGray ~= false and status[elementKey] == "far" or false
end

--- One line per element for /totemruf info.
---@return string
function TotemRange.Report()
    local parts = {}
    for _, element in ipairs(ns.Elements.list) do
        if detail[element.key] then parts[#parts + 1] = element.key .. ": " .. detail[element.key] end
    end
    return #parts > 0 and table.concat(parts, ", ") or "no totems"
end

local ticker = CreateFrame("Frame")
local sum = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    sum = sum + (elapsed or 0)
    if sum < 0.2 then return end
    sum = 0
    if ns.db and ns.catalogByElement and not ns.inactive then TotemRange.Update() end
end)
