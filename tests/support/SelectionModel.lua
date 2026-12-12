-- tests/support/SelectionModel.lua
-- Plain-Lua reference model of the ring gesture (test support only, not part
-- of the addon). tests/test_selection.lua checks the rules on this model and
-- tests/test_secure.lua runs the same gestures through the secure snippet
-- (Core/SecureSnippets.lua) to prove both agree.
--
-- It never casts anything: every input returns a result table.
-- Views:   "closed" | "element" | "totem" | "quick" ("quick" is the favorites
--          ring of the first version, still covered by the model tests)
-- Slots:   provided by slotSource(view, elementKey) -> array of
--          { key = <stable key or nil>, status = "ready" | "locked" | "empty" }
-- Results: { kind = "ignored" | "opened" | "hover" | "element" | "cast" | "blocked" | "canceled", ... }
local _, ns = ...

local Selection = {}
Selection.__index = Selection
ns.Selection = Selection

local function ElementSlots()
    local slots = {}
    for i, element in ipairs(ns.Elements.list) do
        slots[i] = { key = element.key, status = "ready" }
    end
    return slots
end

-- options.persistent ("always show"): the resting state is the element ring.
function Selection.New(slotSource, options)
    assert(type(slotSource) == "function", "slotSource must be a function")
    local self = setmetatable({ slotSource = slotSource, persistent = options and options.persistent or false }, Selection)
    self:Reset()
    return self
end

function Selection:Reset()
    self.holding = nil   -- binding currently held: "select" | "quick" | nil
    if self.persistent then
        self:Open("element")
        return
    end
    self.view = "closed"
    self.element = nil
    self.hovered = nil   -- segment index under the cursor
    self.marked = nil    -- { index, status } of the last blocked release
    self.slots = nil
end

function Selection:GetView() return self.view end
function Selection:GetElement() return self.element end
function Selection:GetSlots() return self.slots end
function Selection:GetHovered() return self.hovered end
function Selection:GetMarked() return self.marked end
function Selection:IsHolding() return self.holding ~= nil end

function Selection:Open(view, element)
    self.view = view
    self.element = element
    self.hovered = nil
    self.marked = nil
    if view == "element" then
        self.slots = ElementSlots()
    else
        self.slots = self.slotSource(view, element) or {}
    end
end

-- Which view each binding owns once a ring is open.
local OWNER = { element = "select", totem = "select", quick = "quick" }

function Selection:Press(binding)
    if self.holding then
        -- Key auto-repeat or a second key while holding: never a confirmation.
        return { kind = "ignored", reason = "holding" }
    end
    if self.view == "closed" or (self.persistent and self.view == "element" and binding == "quick") then
        self:Open(binding == "select" and "element" or "quick")
        self.holding = binding
        return { kind = "opened", view = self.view }
    end
    if OWNER[self.view] ~= binding then
        return { kind = "ignored", reason = "other-ring-open" }
    end
    -- Second gesture on an already open ring (totem ring, or retry after a blocked slot).
    self.holding = binding
    self.marked = nil
    return { kind = "opened", view = self.view }
end

function Selection:Hover(zone, index)
    if self.view == "closed" then return { kind = "ignored", reason = "closed" } end
    local newIndex = (zone == "segment") and index or nil
    self.hovered = newIndex
    return { kind = "hover", index = newIndex }
end

function Selection:Release(binding, zone, index)
    if self.holding ~= binding then
        return { kind = "ignored", reason = "not-holding" }
    end
    self.holding = nil

    if zone ~= "segment" then
        self:Reset()
        return { kind = "canceled" }
    end

    local slot = self.slots and self.slots[index]
    if not slot then
        self:Reset()
        return { kind = "canceled" }
    end

    if self.view == "element" then
        self:Open("totem", slot.key)
        return { kind = "element", element = slot.key }
    end

    if slot.status == "ready" and slot.key then
        local key = slot.key
        self:Reset()
        return { kind = "cast", key = key }
    end

    -- Locked or empty: no spell. The ring stays open and marks the slot.
    local status = slot.status == "locked" and "locked" or "empty"
    self.marked = { index = index, status = status }
    return { kind = "blocked", index = index, status = status }
end

function Selection:Cancel()
    if self.view == "closed" or (self.persistent and self.view == "element") then
        return { kind = "ignored", reason = "resting" }
    end
    self:Reset()
    return { kind = "canceled" }
end
