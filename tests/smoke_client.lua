-- Smoke test for Client/ with a minimal fake WoW API. Catches nil calls and
-- typos; it does not prove in-game behavior. Usage: lua tests/smoke_client.lua
local calls = {}
local shownTexts = {}
local function Obj(kind)
    local o = { kind = kind, attrs = {}, scripts = {}, shown = kind ~= "Frame" }
    return setmetatable(o, { __index = function(t, k)
        if type(k) ~= "string" or not k:match("^%u") then return nil end -- fields stay nil, methods exist
        return function(self, ...)
            calls[k] = (calls[k] or 0) + 1
            if k == "GetAttribute" then return self.attrs[...] end
            if k == "SetAttribute" then
                local name, value = ...
                self.attrs[name] = value
                if self.scripts.OnAttributeChanged then self.scripts.OnAttributeChanged(self, name, value) end
                return
            end
            if k == "SetScript" or k == "HookScript" then local s, f = ...; self.scripts[s] = f; return end
            if k == "Show" then self.shown = true return end
            if k == "Hide" then self.shown = false return end
            if k == "IsShown" then return self.shown end
            if k == "CreateTexture" or k == "CreateMaskTexture" or k == "CreateFontString" or k == "CreateLine" then return Obj("Region") end
            if k == "GetCenter" then return 500, 400 end
            if k == "GetEffectiveScale" then return 1 end
            if k == "GetFrameLevel" then return 1 end
            if k == "GetWidth" then return 1920 end
            if k == "GetHeight" then return self.h or 1080 end
            if k == "SetHeight" then self.h = ...; return end
            if k == "SetSize" then local _, hh = ...; self.h = hh; return end
            if k == "GetStringWidth" then return 80 end
            if k == "SetText" then self.text = ...; shownTexts[#shownTexts + 1] = ...; return end
            if k == "GetMinMaxValues" then return 50, 200 end
            if k == "GetScale" then return self.scale or 1 end
            if k == "SetAlpha" then self.alpha = ...; return end
            if k == "SetTexture" then self.texture = ...; return end
            -- the client: "Cannot set tex coords when texture has mask"
            if k == "SetMask" then self.masked = true; return end
            if k == "SetTexCoord" then assert(not self.masked, "SetTexCoord on a masked texture"); return end
            if k == "GetAlpha" then return self.alpha or 1 end
            if k == "SetScale" then self.scale = ...; return end
            if k == "SetChecked" then self.checked = ...; return end
            if k == "EnableMouse" then self.mouseOff = not ...; return end
            if k == "GetChecked" then return self.checked end
            if k == "SetShown" then self.shown = ... and true or false; return end
            if k == "GetThumbTexture" or k == "GetHighlightTexture" or k == "GetStatusBarTexture" then return Obj("Region") end
            if k == "GetText" then return self.text or "" end
            if k == "HasFocus" then return false end
            if k == "CreateAnimationGroup" or k == "CreateAnimation" then
                local a = Obj("Anim"); calls.anim = (calls.anim or 0) + 1; return a
            end
        end
    end })
end

local frames, allFrames = {}, {}
_G.CreateFrame = function(kind, name) local f = Obj("Frame"); f.shown = false; allFrames[#allFrames + 1] = f; if name then frames[name] = f; _G[name] = f end; return f end
-- One rendered frame: runs every OnUpdate script (watcher + display).
local function Tick()
    for _, f in ipairs(allFrames) do
        if f.scripts.OnUpdate then f.scripts.OnUpdate(f, 0.016) end
    end
end
_G.UIParent = Obj("Frame")
_G.Minimap = Obj("Frame")
_G.GameTooltip = Obj("Frame")
math.atan2 = math.atan2 or math.atan
_G.GetLocale = function() return "deDE" end
_G.GetCursorPosition = function() return 500, 480 end
_G.InCombatLockdown = function() return false end
_G.SecureHandlerSetFrameRef = function() end
_G.ClearOverrideBindings = function() end
_G.UISpecialFrames = {}
_G.tinsert = table.insert
_G.SecureHandlerWrapScript = function() end
_G.ColorPickerFrame = {
    SetupColorPickerAndShow = function(self, info) self.info = info end,
    GetColorRGB = function(self) return unpack(self.rgb) end,
}
-- state drivers: remembered per frame ("[combat] show; hide")
_G.RegisterStateDriver = function(f, state, value) f.driver = value end
_G.UnregisterStateDriver = function(f) f.driver = nil end
_G.UnitExists = function() return false end
_G.GetBuildInfo = function() return "1.60.1", "71346", "Dec 7 2026", 16001 end
_G.WOW_PROJECT_ID = 18
-- Key bindings: a small in-memory binding table.
local bindings = { BUTTON3 = "CLICK TotemrufSelectButton:LeftButton" }
_G.GetBindingKey = function(action)
    local keys = {}
    for key, a in pairs(bindings) do if a == action then keys[#keys + 1] = key end end
    table.sort(keys)
    return unpack(keys)
end
_G.GetBindingAction = function(key) return bindings[key] or "" end
_G.SetBinding = function(key, action) bindings[key] = action end
local savedBindingSets = {}
_G.SaveBindings = function(set) savedBindingSets[#savedBindingSets + 1] = set end
_G.CHARACTER_BINDINGS = 2
local playerClass = "SHAMAN"
_G.UnitClass = function() return "Shaman", playerClass end
_G.GetCurrentBindingSet = function() return 2 end
_G.GetBindingText = function(key) return key end
_G.IsAltKeyDown = function() return false end
_G.IsControlKeyDown = function() return false end
_G.IsShiftKeyDown = function() return true end
_G.ChatFontNormal = {}
_G.GetTime = function() return 100 end
local instanceType = "none"
_G.IsInInstance = function() return instanceType ~= "none", instanceType end
-- Searing Totem (rank II) standing since 50 of 60 seconds.
local SECRET = setmetatable({}, { __lt = function() error("compared a secret value") end,
    __le = function() error("compared a secret value") end })
_G.issecretvalue = function(v) return v == SECRET end
local secretTotems = false
_G.GetTotemInfo = function(slot)
    if secretTotems then return SECRET, SECRET, SECRET, SECRET, SECRET end
    if slot == 1 then return true, "Searing Totem II", 50, 60, 1 end
    return false, "", 0, 0, nil
end
_G.SlashCmdList = {}
_G.unpack = _G.unpack or table.unpack
local printed = {}
_G.print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end printed[#printed + 1] = table.concat(t, " ") end

local SPELLS = { [8071] = "Stoneskin Totem", [3599] = "Searing Totem", [5394] = "Healing Stream Totem", [437009] = "Totemic Call",
    [66842] = "Call of the Elements" }
_G.C_Spell = { GetSpellName = function(id) return SPELLS[id] end, GetSpellTexture = function(id) return id end,
    GetSpellCooldown = function() return { startTime = 0, duration = 0 } end, IsSpellUsable = function() return true, false end }
_G.Enum = { SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1 } }
local BOOK = {
    { name = "Searing Totem", subName = "Rank 1", spellID = 3599, iconID = 1 },
    { name = "Searing Totem", subName = "Rank 2", spellID = 6363, iconID = 1 },
    { name = "Stoneskin Totem", subName = "Rank 1", spellID = 8071, iconID = 2 },
    { name = "Lightning Bolt", subName = "Rank 1", spellID = 403, iconID = 3 },
    { name = "Totemic Call", subName = "", spellID = 437009, iconID = 4 },
    { name = "Call of the Elements", subName = "", spellID = 66842, iconID = 5 },
}
_G.C_SpellBook = {
    GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
    GetSpellBookItemInfo = function(slot) local b = BOOK[slot]; return { itemType = 1, name = b.name, subName = b.subName, spellID = b.spellID, iconID = b.iconID } end,
}

local ns = {}
local toc = assert(io.open("Totemruf/Totemruf.toc"))
for line in toc:lines() do
    line = line:gsub("\r", "")
    if line ~= "" and not line:match("^#") then assert(loadfile("Totemruf/" .. line:gsub("\\", "/")))("Totemruf", ns) end
end
toc:close()

local eventFrame
local created = {}
local origCreate = CreateFrame
-- The event frame was created during loading; re-run Init with a capturing CreateFrame.
_G.CreateFrame = function(...) local f = origCreate(...); created[#created + 1] = f; return f end
assert(loadfile("Totemruf/Client/Init.lua"))("Totemruf", ns)
_G.CreateFrame = origCreate
for _, f in ipairs(created) do if f.scripts.OnEvent then eventFrame = f end end
local OnEvent = eventFrame.scripts.OnEvent
OnEvent(eventFrame, "ADDON_LOADED", "Totemruf")
-- another class: Totemruf stays inactive and creates nothing
playerClass = "WARRIOR"
OnEvent(eventFrame, "PLAYER_LOGIN")
assert(ns.inactive and not frames.TotemrufRing and not frames.TotemrufMinimapButton, "inactive for non-shamans")
assert(not TotemrufDB.welcomed, "no welcome for non-shamans")
SlashCmdList.TOTEMRUF("")
assert(not frames.TotemrufOptions, "no settings window for non-shamans")
-- the shaman logs in
playerClass = "SHAMAN"
ns.inactive = nil
OnEvent(eventFrame, "PLAYER_LOGIN")
OnEvent(eventFrame, "SPELLS_CHANGED")

local ring, display = frames.TotemrufRing, frames.TotemrufDisplay
-- Fresh install: the ring is visible right away and the player is welcomed once.
assert(ns.db.alwaysShow == true and ns.db.barAlwaysShow == true, "visible by default")
assert(ring.attrs.persistent == true and ring.attrs.view == "element", "ring rests visibly after installing")
assert(TotemrufDB.welcomed == true, "welcome message shown")
local welcomed = false
for _, line in ipairs(printed) do if line:find(ns.L.MSG_WELCOME, 1, true) then welcomed = true end end
assert(welcomed, "welcome text printed")
assert(ns.Looks.CurrentPreset(ns.db) == "mist" and ns.db.elementIcons == "symbol", "new players start frameless")
assert(ns.db.hideBlizzardTotemBar and not ns.db.callEffect)
-- The rest of this test starts with the look of the earlier versions ...
ns.Looks.ApplyPreset(ns.db, "bronze")
ns.db.elementIcons, ns.db.hideBlizzardTotemBar, ns.db.callEffect = "auto", false, true
ns.ApplyTheme()
ns.ApplyBlizzardTotemBar()
ns.CombatUI.Apply()
-- ... and drives the key-only mode.
ns.db.alwaysShow, ns.db.barAlwaysShow = false, false
ns.ApplyTheme()
assert(ring.attrs["totem-fire-n"] == 1 and ring.attrs["totem-fire-spell-1"] == "Searing Totem", "fire ring")
assert(ring.attrs["totem-earth-status-1"] == "ready", "stoneskin learned")
assert(ring.attrs["totem-water-status-1"] == "locked", "healing stream not learned")
assert(ring.attrs["totem-water-spell-1"] == false, "locked totem has no spell")

-- Simulate the snippet effects on the header and drive the display.
ring:SetAttribute("view", "element")
Tick()
assert(display.shown, "display shown in element view")
display.scripts.OnUpdate(display)
ring:SetAttribute("element", "fire"); ring:SetAttribute("view", "totem")
Tick()
local function Shown(text)
    for _, t in ipairs(shownTexts) do
        if t == text or (type(t) == "string" and t:find("|cff%x%x%x%x%x%x" .. text .. "|r")) then return true end
    end
    return false
end
assert(Shown("10"), "remaining time of the standing Searing Totem")
-- combat: GetTotemInfo is secret; the learned duration + cast events keep the timer
secretTotems = true
shownTexts = {}
Tick(); Tick(); Tick(); Tick(); Tick(); Tick(); Tick(); Tick(); Tick(); Tick(); Tick(); Tick(); Tick(); Tick()
assert(ns.ActiveTotems().fire, "known totem still tracked in combat")
OnEvent(eventFrame, "UNIT_SPELLCAST_SUCCEEDED", "player", nil, 3599) -- placed again at t=100
assert(ns.ActiveTotems().fire.start == 100 and ns.ActiveTotems().fire.duration == 60, "new placement tracked")
OnEvent(eventFrame, "UNIT_SPELLCAST_SUCCEEDED", "player", nil, SECRET) -- secret spell id: ignored
secretTotems = false
ring:SetAttribute("marked", 1)
Tick()
ring:SetAttribute("result", "cast:Searing Totem")
ring:SetAttribute("seq", 1)
Tick()
OnEvent(eventFrame, "UNIT_SPELLCAST_SUCCEEDED", "player", nil, 3599)
assert(frames.TotemrufCallEffect and frames.TotemrufCallEffect.shown, "call animation plays after a confirmed cast")
-- rank casts are matched by the base name
ns.NoteAttempt("Searing Totem(Rank 1)")
OnEvent(eventFrame, "UNIT_SPELLCAST_SUCCEEDED", "player", nil, 3599)
-- option off: no animation
ns.db.callEffect = false
frames.TotemrufCallEffect.shown = false
ns.NoteAttempt("Searing Totem")
OnEvent(eventFrame, "UNIT_SPELLCAST_SUCCEEDED", "player", nil, 3599)
assert(not frames.TotemrufCallEffect.shown, "option off: no animation")
ns.db.callEffect = true
ring:SetAttribute("view", "closed")
Tick()
assert(not display.shown)

for _, cmd in ipairs({ "info", "scan", "preview", "preview feuer", "preview", "theme bar", "preview erde", "theme runes", "theme", "debug", "close" }) do
    SlashCmdList.TOTEMRUF(cmd)
end
-- Settings window: open, switch theme, scale, edit + lock position, language.
SlashCmdList.TOTEMRUF("")
local panel = frames.TotemrufOptions
assert(panel and panel.shown, "options window shown")
panel.scripts.OnShow(panel)
panel.cards[2].scripts.OnClick(panel.cards[2])
assert(ns.db.theme == "bar", "theme card switches theme")
assert(ns.Ring.GetMode() == "bar" and ring.attrs.mode == "bar", "bar mode active")
local bar = frames.TotemrufBar
assert(bar and not bar.shown, "bar hidden until the binding opens it")
assert(ns.Ring.SetPreview("element") and bar.shown, "preview shows the bar")
ns.Ring.SetPreview(nil)
assert(not bar.shown)
panel.move.scripts.OnClick(panel.move)
assert(ns.Ring.IsEditing() and bar.shown, "bar edit mode")
panel.move.scripts.OnClick(panel.move)
assert(not ns.Ring.IsEditing())
panel.cards[1].scripts.OnClick(panel.cards[1])
assert(ns.db.theme == "runes" and ns.Ring.GetMode() == "ring")
panel.ringScale.scripts.OnValueChanged(panel.ringScale, 112)
assert(math.abs(ns.db.scale - 1.10) < 1e-9, "scale snaps to 5 %: " .. ns.db.scale)
panel.move.scripts.OnClick(panel.move)
assert(ns.Ring.IsEditing(), "edit mode on")
assert(panel.move.text.text == ns.L.COMBAT_MOVE_DONE, "the button ends the move mode")
assert(display.shown, "preview visible while editing")
panel.move.scripts.OnClick(panel.move)
assert(not ns.Ring.IsEditing(), "lock ends edit mode")
assert(type(ns.db.position.x) == "number")
-- Always show: ring rests visibly on the element choice, cast returns there.
panel.ringShowButtons[3].scripts.OnClick(panel.ringShowButtons[3])
assert(ns.db.alwaysShow == true and not ns.db.ringHover)
assert(ring.attrs.persistent == true and ring.attrs.view == "element", "persistent rest state")
Tick()
assert(display.shown, "ring visible without input")
assert(ns.Ring.SetPreview("totem", "fire"), "preview allowed while resting")
ns.Ring.SetPreview(nil)
-- edit mode while "always show": the secure click area must not catch the drag
local clickArea = frames.TotemrufRingClickArea
assert(clickArea and not clickArea.mouseOff, "ring click area takes the mouse")
assert(not frames.TotemrufSelectButton.attrs["_binding_override"], "no global mouse override")
assert(ns.Ring.SetEditMode(true), "edit mode with always show")
assert(clickArea.mouseOff, "secure click area switched off while editing")
assert(ns.Ring.SetEditMode(false))
assert(not clickArea.mouseOff, "restored after editing")
ns.Ring.SetPreview(nil)
-- mouseover: the resting ring fades out, a set switch flashes the set
panel.ringShowButtons[2].scripts.OnClick(panel.ringShowButtons[2])
assert(ns.db.alwaysShow == true and ns.db.ringHover == true, "ring on mouseover")
for i = 1, 60 do Tick() end
assert(display.alpha ~= nil and display.alpha < 0.5, "resting ring invisible on mouseover mode")
-- an open totem ring ("stay in the ring") also fades when the mouse is away
ring:SetAttribute("element", "fire"); ring:SetAttribute("view", "totem")
display.alpha = 1
for i = 1, 120 do Tick() end
assert(display.alpha < 0.5, "open totem ring fades on mouseover mode")
ring:SetAttribute("holding", true)
for i = 1, 30 do Tick() end
assert(display.alpha > 0.9, "visible while the key is held")
ring:SetAttribute("holding", nil); ring:SetAttribute("element", nil); ring:SetAttribute("view", "element")
panel.ringShowButtons[1].scripts.OnClick(panel.ringShowButtons[1])
assert(ring.attrs.persistent == nil and ring.attrs.view == "closed")
Tick()
assert(not display.shown)
-- Minimap icon: shown by default, option hides it, drag moves it.
local mm = frames.TotemrufMinimapButton
assert(mm and mm.shown, "minimap icon shown by default")
mm.scripts.OnClick(mm, "RightButton"); assert(ns.Ring.IsPreview(), "right click: preview")
mm.scripts.OnClick(mm, "RightButton"); assert(not ns.Ring.IsPreview())
mm.scripts.OnEnter(mm); mm.scripts.OnLeave(mm)
mm.scripts.OnDragStart(mm); mm.scripts.OnUpdate(mm); mm.scripts.OnDragStop(mm)
assert(type(ns.db.minimap.angle) == "number")
panel.minimap.checked = false
panel.minimap.scripts.OnClick(panel.minimap)
assert(not mm.shown and ns.db.minimap.show == false, "option hides the icon")
panel.minimap.checked = true
panel.minimap.scripts.OnClick(panel.minimap)
assert(mm.shown)
-- Totem duration option
shownTexts = {}
ring:SetAttribute("view", "element"); Tick(); Tick() -- timers follow one frame after the view
assert(Shown("10"), "element ring shows the remaining time next to the name")
-- bar: the fire tile shows the remaining time too
shownTexts = {}
panel.cards[2].scripts.OnClick(panel.cards[2])
ns.Ring.SetPreview("element")
ns.Bar.UpdateTimers()
assert(Shown("10"), "bar tile shows the remaining time")
ns.Ring.SetPreview(nil)
panel.cards[1].scripts.OnClick(panel.cards[1])
panel.timers.checked = false
panel.timers.scripts.OnClick(panel.timers)
assert(ns.db.showTimers == false)
panel.timers.checked = true
panel.timers.scripts.OnClick(panel.timers)
ring:SetAttribute("view", "closed"); Tick()

-- Show all ranks: Searing Totem has ranks 1-2 in the fake spellbook.
-- Utility satellite: Totemic Call at 225 degrees, angle configurable in the options.
assert(ring.attrs["sat-n"] == 2 and ring.attrs["sat-spell-1"] == "Totemic Call" and ring.attrs["sat-spell-2"] == "Call of the Elements", "Totemic Call + Call of the Elements satellites")
assert(ring.attrs.size >= 2 * (150 + 17), "secure frame covers the satellites")
local row = panel.ringUtilityRows[1]
local barRow = panel.barUtilityRows[1]
assert(row, "utility row in the options")
row.slider.scripts.OnValueChanged(row.slider, 92)
assert(ns.db.utility.totemic_call.angle == 90, "angle snaps to 15 degrees")
assert(math.abs(ring.attrs["sat-x-1"] - 150) < 1e-6, "satellite moved to the right")
assert(ns.Ring.IsPreview(), "preview shows the change")
row.check.checked = false
row.check.scripts.OnClick(row.check)
assert(ring.attrs["sat-n"] == 1 and ring.attrs["sat-spell-1"] == "Call of the Elements", "Totemic Call hidden")
row.check.checked = true
row.check.scripts.OnClick(row.check)
-- bar: Totemic Call can be removed from the bar separately
local utilityInBar = function()
    for _, b in ipairs(allFrames) do
        if b.spellID == 437009 and b.shown and b.attrs.type == "spell" then return true end
    end
    return false
end
assert(utilityInBar(), "Totemic Call button in the bar")
barRow.check.checked = false
barRow.check.scripts.OnClick(barRow.check)
assert(ns.db.utility.totemic_call.bar == false and not utilityInBar(), "removed from the bar")
assert(ring.attrs["sat-spell-1"] == "Totemic Call", "still at the ring")
barRow.check.checked = true
barRow.check.scripts.OnClick(barRow.check)
assert(utilityInBar())
ns.db.utility.totemic_call.angle = 225; ns.RebuildTotems()
-- Hide Blizzard's totem bar
assert(panel.hideBar, "hide totem bar option")
panel.hideBar.checked = true
panel.hideBar.scripts.OnClick(panel.hideBar)
assert(ns.db.hideBlizzardTotemBar == true)
panel.hideBar.checked = false
panel.hideBar.scripts.OnClick(panel.hideBar)
assert(ns.db.hideBlizzardTotemBar == false)
assert(panel.effect, "call animation option exists")
panel.effect.checked = false
panel.effect.scripts.OnClick(panel.effect)
assert(ns.db.callEffect == false)
panel.effect.checked = true
panel.effect.scripts.OnClick(panel.effect)
assert(ns.db.callEffect == true)
assert(ns.Bar.GetHandle(), "bar has the logo handle")
panel.ranks.checked = true
panel.ranks.scripts.OnClick(panel.ranks)
assert(ns.db.showRanks)
assert(ring.attrs["totem-fire-ranks-1"] == 1, "fan for Searing Totem")
assert(ring.attrs["totem-fire-rank-1-1"] == "Searing Totem(Rank 1)")
assert(ring.attrs["fan-outer"] == 160 and ring.attrs.size >= 336, "secure frame covers the fan")
ring:SetAttribute("element", "fire"); ring:SetAttribute("view", "totem"); Tick()
panel.ranks.checked = false
panel.ranks.scripts.OnClick(panel.ranks)
assert(ring.attrs["totem-fire-ranks-1"] == 0 and ring.attrs["fan-outer"] == false)
ring:SetAttribute("view", "closed"); Tick()
-- Profiles: a fresh character starts in the standard profile with the recommended sets
do
    -- switching sets while the ring is hidden shows the new set for a moment
    ns.charDB.displayMode = "sets"; ns.ApplyTheme()
    local now = 100
    _G.GetTime = function() return now end
    ns.charDB.activeSet = 0
    ns.SetActiveSet(2, true)
    Tick()
    assert(display.shown and ns.Ring.IsPreview(), "new set flashed")
    now = 104
    for i = 1, 60 do Tick() end
    assert(not ns.Ring.IsPreview(), "flash ended")
    _G.GetTime = function() return 100 end
    ns.charDB.activeSet = 0
    ns.charDB.displayMode = "classic"; ns.ApplyTheme()
end
assert(ns.ProfileName() == "Standard", "standard profile")
assert(#ns.charDB.sets == 4 and ns.charDB.sets[2].name == "Dungeon", "recommended sets")
assert(TotemrufDB.profiles.Standard.sets == ns.charDB.sets, "sets live in the profile")
ns.charDB.sets = {}
ns.charDB.activeSet = 0
ns.RebuildTotems()

-- Sets -----------------------------------------------------------------------
panel.tabs[4].scripts.OnClick(panel.tabs[4])
local setsPage = panel.pages[4]
assert(setsPage.shown, "sets tab shown")
setsPage.new.scripts.OnClick(setsPage.new)
assert(#ns.charDB.sets == 1 and ns.charDB.sets[1].name == "Set 1", "new set")
-- choose Searing Totem (rank 1) for the fire slot via the dropdown
local editor = setsPage.editor
ns.db.showRanks = true; ns.RebuildTotems()
ns.OptionsSets.RefreshSets()
-- open the dropdown of slot 4 (fire) and pick entries by label
local function PickEntry(label)
    for _, f in ipairs(allFrames) do
        if f.entries then
            for _, e in ipairs(f.entries) do
                if e.text and e.text.text == label then e.scripts.OnClick(e); return true end
            end
        end
    end
    return false
end
-- list editor: add Stoneskin (earth filter), then Searing rank 1 (fire filter)
local function Dropdown()
    for _, f in ipairs(allFrames) do if f.filters then return f end end
end
editor.add.scripts.OnClick(editor.add)
assert(PickEntry("Stoneskin Totem"), "earth totem entry")
editor.add.scripts.OnClick(editor.add)
local dd = Dropdown()
dd.filters[4].scripts.OnClick(dd.filters[4]) -- fire
assert(PickEntry("Searing Totem (Rang 1)") or PickEntry("Searing Totem (Rank 1)"), "rank entry in the dropdown")
local list = ns.charDB.sets[1].list
assert(#list == 2 and list[1].key == "stoneskin" and list[2].key == "searing" and list[2].rank == "Rank 1")
assert(list[1].call and list[2].call, "first totem of each element is ticked for Call of the Elements")
assert(ring.attrs["set-1-n"] == 2, "set ring has as many segments as totems")
assert(ring.attrs["set-1-spell-1"] == "Stoneskin Totem" and ring.attrs["set-1-spell-2"] == "Searing Totem(Rank 1)", "secure set slots")
-- reorder: move Searing up, then back down
local rows = {}
for _, f in ipairs(allFrames) do if f.slotRow then rows[#rows + 1] = f end end
assert(#rows == ns.Sets.MAX_TOTEMS, "eight row widgets")
rows[2].up.scripts.OnClick(rows[2].up)
assert(list[1].key == "searing" and ring.attrs["set-1-spell-1"] == "Searing Totem(Rank 1)", "moved up")
rows[1].down.scripts.OnClick(rows[1].down)
assert(list[1].key == "stoneskin")
-- change a totem through its row: earth row -> Stoneskin stays earth filter
rows[1].scripts.OnClick(rows[1])
assert(Dropdown().filters[1].glow.shown, "dropdown opens with the totem's element")
assert(PickEntry("Stoneskin Totem"))
-- set key: ring behavior opens set 1
assert(frames.TotemrufSet1Button.attrs["open-set"] == 1 and not frames.TotemrufSet1Button.attrs.sequence)
assert(frames.TotemrufSet2Button.attrs.sequence == true and frames.TotemrufSet2Button.attrs.type == nil, "unused set key is inert")
-- sequence behavior
editor.behaviors[2].scripts.OnClick(editor.behaviors[2])
assert(ns.charDB.sets[1].behavior == "sequence")
assert(frames.TotemrufSet1Button.attrs.type == "macro")
assert(frames.TotemrufSet1Button.attrs.macrotext == "/castsequence reset=10/combat Stoneskin Totem, Searing Totem(Rank 1)", frames.TotemrufSet1Button.attrs.macrotext)
setsPage.resetSlider.scripts.OnValueChanged(setsPage.resetSlider, 24)
assert(ns.db.sequenceReset == 25, "pause snaps to 5 s")
assert(frames.TotemrufSet1Button.attrs.macrotext == "/castsequence reset=25/combat Stoneskin Totem, Searing Totem(Rank 1)")
setsPage.resetSlider.scripts.OnValueChanged(setsPage.resetSlider, 0)
assert(frames.TotemrufSet1Button.attrs.macrotext:find("^/castsequence reset=combat "), "0 = combat only")
setsPage.resetSlider.scripts.OnValueChanged(setsPage.resetSlider, 10)
-- all at once (Call of the Elements)
editor.behaviors[3].scripts.OnClick(editor.behaviors[3])
assert(ns.charDB.sets[1].behavior == "call")
assert(frames.TotemrufSet1Button.attrs.macrotext == "/click TotemrufSet1Slot1\n/click TotemrufSet1Slot4\n/cast Call of the Elements",
    tostring(frames.TotemrufSet1Button.attrs.macrotext))
local s1 = frames.TotemrufSet1Slot1
assert(s1.attrs.type == "multispell" and s1.attrs.action == 134 and s1.attrs.spell == 8071, "earth slot enters Stoneskin")
assert(frames.TotemrufSet1Slot4.attrs.action == 133 and frames.TotemrufSet1Slot4.attrs.spell == 3599, "fire slot: rank 1 spell id")
assert(frames.TotemrufSet1Slot2.attrs.type == nil, "empty water slot stays untouched")
editor.behaviors[1].scripts.OnClick(editor.behaviors[1])
assert(frames.TotemrufSet1Slot1.attrs.type == nil, "slot buttons inert outside 'call'")
-- display mode "sets": the ring starts with the set choice
panel.modeButtons[2].scripts.OnClick(panel.modeButtons[2])
assert(ns.charDB.displayMode == "sets" and ring.attrs["start-view"] == "setchoice")
ring:SetAttribute("view", "setchoice"); Tick(); Tick()
assert(display.shown, "set choice ring drawn")
ring:SetAttribute("set", 1); ring:SetAttribute("view", "set"); Tick(); Tick()
ring:SetAttribute("view", "closed"); ring:SetAttribute("set", nil); Tick()
-- bar in sets mode: one group per set
panel.tabs[1].scripts.OnClick(panel.tabs[1])
panel.cards[2].scripts.OnClick(panel.cards[2])
assert(ns.Bar.groups and #ns.Bar.groups == 1 and ns.Bar.groups[1].key == "set1", "bar shows the set")
panel.cards[1].scripts.OnClick(panel.cards[1])
panel.tabs[4].scripts.OnClick(panel.tabs[4])
panel.modeButtons[1].scripts.OnClick(panel.modeButtons[1])
assert(ring.attrs["start-view"] == "element")
-- active set: star click, the "active set" key follows, automatic by situation
local active = frames.TotemrufActiveSetButton
assert(active and active.attrs.sequence == true and active.attrs.type == nil, "no active set: inert")
local star
for _, f in ipairs(allFrames) do if f.star and f.shown then star = f.star break end end
assert(star, "star on the set list entry")
star.scripts.OnClick(star)
assert(ns.charDB.activeSet == 1, "star makes set 1 active")
assert(active.attrs["open-set"] == 1, "active key opens set 1 (ring behavior)")
star.scripts.OnClick(star)
assert(ns.charDB.activeSet == 0, "second click: no active set")
editor.auto[2].checked = true -- dungeon
editor.auto[2].scripts.OnClick(editor.auto[2])
assert(ns.charDB.sets[1].auto.dungeon == true)
instanceType = "party"
OnEvent(eventFrame, "PLAYER_ENTERING_WORLD")
assert(ns.charDB.activeSet == 1, "entering a dungeon activates the dungeon set")
instanceType = "none"
-- second set: keys "next/previous set" cycle, "active in" moves, auto switch can be off
setsPage.new.scripts.OnClick(setsPage.new)
assert(#ns.charDB.sets == 2)
local nextKey = frames.TotemrufNextSetButton
assert(nextKey and nextKey.attrs.delta == 1 and nextKey.attrs._onclick, "secure next-set key")
assert(frames.TotemrufPrevSetButton.attrs.delta == -1)
assert(ring.attrs["set-count"] == 2, "ring knows the number of sets")
-- a switch made in secure code reaches the settings via the watcher
ring:SetAttribute("active-set", 2); Tick()
assert(ns.charDB.activeSet == 2, "secure switch taken over")
ring:SetAttribute("active-set", 1); Tick()
ns.SetActiveSet(ns.Sets.Cycle(ns.charDB.sets, ns.charDB.activeSet, 1))
assert(ns.charDB.activeSet == 2, "next set")
ns.SetActiveSet(ns.Sets.Cycle(ns.charDB.sets, ns.charDB.activeSet, 1))
assert(ns.charDB.activeSet == 1, "wraps to the first")
ns.SetActiveSet(ns.Sets.Cycle(ns.charDB.sets, ns.charDB.activeSet, -1))
assert(ns.charDB.activeSet == 2, "previous set")
editor.auto[2].checked = true -- set 2 (selected) takes "dungeon" from set 1
editor.auto[2].scripts.OnClick(editor.auto[2])
assert(ns.charDB.sets[2].auto.dungeon and not ns.charDB.sets[1].auto.dungeon, "dungeon belongs to one set")
setsPage.autoSwitch.checked = false
setsPage.autoSwitch.scripts.OnClick(setsPage.autoSwitch)
ns.SetActiveSet(ns.Sets.Cycle(ns.charDB.sets, ns.charDB.activeSet, 1)) -- manual: set 1
instanceType = "raid"; OnEvent(eventFrame, "PLAYER_ENTERING_WORLD")
instanceType = "party"; OnEvent(eventFrame, "ZONE_CHANGED_NEW_AREA")
assert(ns.charDB.activeSet == 1, "auto switch off: manual choice stays")
setsPage.autoSwitch.checked = true
setsPage.autoSwitch.scripts.OnClick(setsPage.autoSwitch)
assert(ns.charDB.activeSet == 2, "auto switch on again: dungeon set active")
instanceType = "none"
editor.delete.scripts.OnClick(editor.delete) -- remove set 2 again
assert(#ns.charDB.sets == 1 and ns.charDB.activeSet == 0)
local selectFirst
for _, f in ipairs(allFrames) do if f.star and f.shown then selectFirst = f break end end
selectFirst.scripts.OnClick(selectFirst)
assert(editor.key == nil, "no key field in the set editor any more")
-- set key capture (tab Key bindings -> Advanced): SHIFT-1. Key fields only
-- take the keyboard while waiting.
panel.tabs[5].scripts.OnClick(panel.tabs[5])
panel.pages[5].advanced.scripts.OnClick(panel.pages[5].advanced)
local setKeyField
for _, f in ipairs(allFrames) do
    if f.action == "CLICK TotemrufSet1Button:LeftButton" and f.slot == 1 then setKeyField = f end
end
assert(setKeyField, "set key field under Advanced")
assert(setKeyField.scripts.OnKeyDown == nil, "idle key field does not catch keys (W/A/S/D)")
setKeyField.scripts.OnClick(setKeyField, "LeftButton")
assert(setKeyField.scripts.OnKeyDown, "capturing field takes the keyboard")
setKeyField.scripts.OnKeyDown(setKeyField, "1")
assert(setKeyField.scripts.OnKeyDown == nil, "keyboard given back after the key")
assert(savedBindingSets[#savedBindingSets] == 2, "Totemruf keys are saved per character")
-- F keys are accepted like any other key
setKeyField.scripts.OnClick(setKeyField, "LeftButton")
setKeyField.scripts.OnKeyDown(setKeyField, "F2")
assert(bindings["SHIFT-F2"] == "CLICK TotemrufSet1Button:LeftButton", "F key bound")
setKeyField.scripts.OnClick(setKeyField, "LeftButton")
setKeyField.scripts.OnKeyDown(setKeyField, "1")
assert(bindings["SHIFT-1"] == "CLICK TotemrufSet1Button:LeftButton", "set key bound")
panel.pages[5].advanced.scripts.OnClick(panel.pages[5].advanced)
panel.tabs[4].scripts.OnClick(panel.tabs[4])
-- key bindings page lists select + set 1
panel.tabs[5].scripts.OnClick(panel.tabs[5])
assert(panel.pages[5].shown)
-- set keys are folded away until "advanced" is opened
local keysPage = panel.pages[5]
assert(keysPage.advanced and not keysPage.showSetKeys, "set keys folded by default")
assert(keysPage.fieldsFold and not keysPage.showFields, "field keys folded by default")
keysPage.fieldsFold.scripts.OnClick(keysPage.fieldsFold)
assert(keysPage.showFields, "fields open")
local field3
for _, f in ipairs(allFrames) do
    if f.action == "CLICK TotemrufField3Button:LeftButton" and f.slot == 1 then field3 = f end
end
assert(field3, "field 3 key row")
field3.scripts.OnClick(field3, "LeftButton")
field3.scripts.OnKeyDown(field3, "3")
assert(bindings["SHIFT-3"] == "CLICK TotemrufField3Button:LeftButton", "field key bound by the player")
assert(frames.TotemrufField3Button and frames.TotemrufField3Button.attrs.field == 3, "secure field key")
keysPage.advanced.scripts.OnClick(keysPage.advanced)
assert(keysPage.showSetKeys and not keysPage.showFields, "only one fold open")
keysPage.advanced.scripts.OnClick(keysPage.advanced)
keysPage.advanced.scripts.OnClick(keysPage.advanced)
assert(keysPage.showSetKeys, "advanced opens the set keys")
keysPage.advanced.scripts.OnClick(keysPage.advanced)
assert(not keysPage.showSetKeys)
-- tooltip option
panel.tabs[1].scripts.OnClick(panel.tabs[1])
panel.tooltips.checked = false
panel.tooltips.scripts.OnClick(panel.tooltips)
assert(ns.db.showTooltips == false)
panel.tooltips.checked = true
panel.tooltips.scripts.OnClick(panel.tooltips)
assert(ns.db.showTooltips == true)
-- after placing: stay in the ring
panel.tabs[2].scripts.OnClick(panel.tabs[2])
panel.afterCastButtons[2].scripts.OnClick(panel.afterCastButtons[2])
assert(ns.db.afterCast == "stay" and ring.attrs.stay == true, "stay option reaches the secure ring")
panel.afterCastButtons[1].scripts.OnClick(panel.afterCastButtons[1])
assert(ns.db.afterCast == "return" and ring.attrs.stay == nil)
-- own set icon via the picker
_G.GetMacroIcons = function(t) t[#t + 1] = 134400; t[#t + 1] = "INV_Misc_QuestionMark" end
editor.iconButton.scripts.OnClick(editor.iconButton)
local picker = frames.TotemrufIconPicker
assert(picker and picker.shown, "picker open")
local cellsShown = 0
for _, f in ipairs(allFrames) do if f.value == 134400 then f.scripts.OnClick(f); cellsShown = cellsShown + 1 end end
assert(cellsShown == 1 and ns.charDB.sets[1].icon == 134400, "icon picked")
assert(ns.Ring.GetSets()[1].icon == 134400, "resolved set carries the icon")
for _, f in ipairs(allFrames) do if f.value == false then f.scripts.OnClick(f) end end
assert(ns.charDB.sets[1].icon == nil, "auto again")
ns.IconPicker.Close()
-- rename and delete
editor.name.text = "Dungeon"
editor.name.scripts.OnEnterPressed(editor.name)
assert(ns.charDB.sets[1].name == "Dungeon")
assert(_G["BINDING_NAME_CLICK TotemrufSet1Button:LeftButton"] == "Set – Dungeon", _G["BINDING_NAME_CLICK TotemrufSet1Button:LeftButton"])
assert(_G["BINDING_NAME_CLICK TotemrufSet2Button:LeftButton"]:find("^Set 2 %("), "unused set slot keeps its number")
editor.delete.scripts.OnClick(editor.delete)
assert(#ns.charDB.sets == 0)
assert(ns.charDB.activeSet == 0, "deleting the active set clears it")
assert(frames.TotemrufActiveSetButton.attrs.type == nil and frames.TotemrufActiveSetButton.attrs["open-set"] == nil)
ns.db.showRanks = false; ns.RebuildTotems()
panel.tabs[1].scripts.OnClick(panel.tabs[1])

-- settings window: nine pages, an intro per page, the quick check on Start
assert(#panel.tabs == 9 and #panel.pages == 9, "nine pages")
panel.tabs[1].scripts.OnClick(panel.tabs[1])
assert(panel.intro.text == ns.L.INTRO_START, "intro of the page")
assert(panel.tabs[2].state.text == ns.L.STATE_ON and panel.tabs[7].state.text == ns.L.STATE_OFF, "side bar: what is on")
assert(not panel.ringBanner.shown and panel.barBanner.shown, "the bar page says that the ring is in use")
assert(panel.readySet.text and panel.readySet.text ~= "", "quick check shows the active set")
panel.tabs[9].scripts.OnClick(panel.tabs[9])
assert(panel.pages[9].shown and panel.intro.text == ns.L.INTRO_GENERAL, "page General")
-- element pictures: drawn symbols or game icons in ring and bar
panel.elementIcons[3].scripts.OnClick(panel.elementIcons[3])
assert(ns.db.elementIcons == "spell")
panel.elementIcons[2].scripts.OnClick(panel.elementIcons[2])
assert(ns.db.elementIcons == "symbol")
panel.elementIcons[1].scripts.OnClick(panel.elementIcons[1])
assert(ns.db.elementIcons == "auto")
-- pages Shocks and Maelstrom: displays, move mode
panel.tabs[7].scripts.OnClick(panel.tabs[7])
assert(panel.pages[7].shown and panel.title.text == ns.L.SECTION_SHOCKS, "page Shocks")
assert(not ns.db.shockBar and not ns.db.maelstrom, "combat displays are off by default")
assert(not panel.shockStyle.block.shown and not panel.maelstromForm.block.shown, "a display that is off has nothing to set")
panel.shockShow.checked = true
panel.shockShow.scripts.OnClick(panel.shockShow)
local shockBar = frames.TotemrufShockBar
assert(ns.db.shockBar and shockBar, "shock bar created")
assert(panel.shockStyle.block.shown and panel.startShock.checked and panel.tabs[7].state.text == ns.L.STATE_ON)
assert(ns.CombatUI.ShockCount() >= 0)
panel.shockCombat.checked = true
panel.shockCombat.scripts.OnClick(panel.shockCombat)
assert(ns.db.shockCombatOnly and (ns.CombatUI.ShockCount() == 0 or shockBar.driver == "[combat] show; hide"), "only in combat")
panel.shockShape[2].scripts.OnClick(panel.shockShape[2])
assert(ns.db.shockShape == "square")
panel.maelstromShow.checked = true
panel.maelstromShow.scripts.OnClick(panel.maelstromShow)
local maelstrom = frames.TotemrufMaelstrom
assert(ns.db.maelstrom and maelstrom and maelstrom.shown, "Maelstrom display shown")
for i = 1, 5 do
    panel.maelstromForm[i].scripts.OnClick(panel.maelstromForm[i])
    Tick()
end
assert(ns.db.maelstromForm == "arc")
assert(not panel.maelstromPlace.block.shown, "the arc has no place to choose")
panel.maelstromForm[4].scripts.OnClick(panel.maelstromForm[4])
-- every style, arrangement and place of the shock bar; docks come and go
local function Docked(l, b, w, h)
    local f = Obj("Frame"); f.GetRect = function() return l, b, w, h end
    return f
end
for _, withDocks in ipairs({ false, true }) do
    _G.PlayerCastingBarFrame = withDocks and Docked(800, 300, 200, 20) or nil
    _G.PlayerFrame = withDocks and { PlayerFrameContent = { PlayerFrameContentMain = {
        ManaBarArea = { ManaBar = Docked(400, 200, 120, 10) }, HealthBarsContainer = Docked(400, 212, 120, 20) } } } or nil
    for _, choice in ipairs({ panel.shockStyle, panel.shockForm, panel.shockPlace, panel.maelstromPlace }) do
        for _, button in ipairs(choice) do
            button.scripts.OnClick(button)
            assert(choice.value == button.value, "chosen: " .. tostring(button.value))
            Tick()
        end
    end
    assert((ns.Dock.Rect("player") ~= nil) == withDocks and (maelstrom.docked == true) == withDocks, "docked to the player frame")
end
maelstrom.mover.scripts.OnDragStart(maelstrom.mover)
maelstrom.mover.scripts.OnDragStop(maelstrom.mover)
assert(ns.db.maelstromDockOffset.x == 0, "not moved: no distance to the dock")
panel.shockStyle[1].scripts.OnClick(panel.shockStyle[1])
panel.shockForm[1].scripts.OnClick(panel.shockForm[1])
panel.shockPlace[1].scripts.OnClick(panel.shockPlace[1])
panel.maelstromPlace[1].scripts.OnClick(panel.maelstromPlace[1])
panel.maelstromForm[3].scripts.OnClick(panel.maelstromForm[3])
assert(ns.db.maelstromForm == "bar" and ns.db.maelstromPlace == "free")
local move = panel.move
move.scripts.OnClick(move)
assert(ns.CombatUI.IsMoving() and ns.Ring.IsEditing() and move.text.text == ns.L.COMBAT_MOVE_DONE, "everything moves")
assert(maelstrom.mover.shown, "draggable cover")
maelstrom.mover.scripts.OnDragStop(maelstrom.mover)
assert(type(ns.db.maelstromPosition.x) == "number")
panel.tabs[8].scripts.OnClick(panel.tabs[8])
assert(ns.CombatUI.IsMoving(), "the move mode stays on the next page")
panel.scripts.OnEvent(panel, "PLAYER_REGEN_DISABLED")
assert(not ns.CombatUI.IsMoving() and not ns.Ring.IsEditing() and move.text.text == ns.L.COMBAT_MOVE, "a fight ends the move mode")
ns.db.maelstromPosition = { x = 5, y = 5 }
panel.resetButtons.maelstrom.scripts.OnClick(panel.resetButtons.maelstrom)
assert(ns.db.maelstromPosition.y == ns.Combat.DEFAULT_MAELSTROM_POSITION.y, "reset one display")
-- color at full stacks: suggestions, the game's color picker, a short preview
do
    local colors = panel.maelstromColor
    assert(colors.own and colors[1].glow.shown and not colors.own.glow.shown, "gold is the default")
    colors[3].scripts.OnClick(colors[3])
    assert(ns.db.maelstromColor == "FF4D4D" and colors[3].glow.shown and not colors[1].glow.shown, "red chosen")
    assert(maelstrom.shown, "preview on the display")
    colors.own.scripts.OnClick(colors.own)
    local info = _G.ColorPickerFrame.info
    assert(info.r == 1 and math.abs(info.g - 0x4D / 255) < 1e-9, "starts with the current color")
    _G.ColorPickerFrame.rgb = { 0, 1, 0 }
    info.swatchFunc()
    assert(ns.db.maelstromColor == "00FF00" and colors.own.glow.shown and not colors[3].glow.shown, "own color")
    info.cancelFunc()
    assert(ns.db.maelstromColor == "FF4D4D", "cancel brings the old color back")
    colors[1].scripts.OnClick(colors[1])
    assert(ns.db.maelstromColor == ns.Combat.DEFAULT_FULL_COLOR)
end
-- Maelstrom in combat: the client's aura container fills a display of its own
do
    local slot, made = nil, {}
    local create = _G.CreateFrame
    _G.CreateFrame = function(kind, ...)
        local f = create(kind, ...)
        f.made = kind
        made[#made + 1] = f
        f.SetClipsChildren = function(self) self.clips = true end
        f.SetSize = function(self, w) self.w = w end
        f.SetPoint = function(self, _, _, _, x) self.x = x end
        if kind == "AuraContainer" then
            f.AddAuraSlot = function(_, key, filter, spec)
                slot = { key = key, filter = filter, spec = spec, button = create("Button") }
                slot.button.SetApplicationBar = function(_, bar, range) slot.bar, slot.range = bar, range end
                spec.initializeFrame(slot.button)
            end
            f.SetAuraSlotCandidateFilters = function(_, _, filters) slot.ids = filters.includeSpellIDs end
        end
        return f
    end
    _G.C_XMLUtil = { GetTemplateInfo = function() return {} end }
    local secret, stacks = false, 2
    _G.C_Secrets = { ShouldAurasBeSecret = function() return secret end }
    _G.C_UnitAuras = {
        GetPlayerAuraBySpellID = function()
            assert(not secret, "Auras cannot be accessed when secret while tainted")
        end,
        GetAuraDataByIndex = function(_, i)
            assert(not secret, "Auras cannot be accessed when secret while tainted")
            return i == 1 and { name = "Maelstrom Weapon", spellId = 999123, applications = stacks } or nil
        end,
    }
    -- a form not used before: ns.AuraStacks was not available when the others were made
    local Stacks = ns.AuraStacks.Create(maelstrom, { 53817 }, 5, function(_, canvas) canvas:CreateTexture() end)
    assert(Stacks and ns.AuraStacks.status == "ready", ns.AuraStacks.status)
    assert(slot.filter == "HELPFUL" and slot.spec.candidateFilters.includeSpellIDs[53817], "only this buff")
    assert(slot.range.minApplications == 0 and slot.range.maxApplications == 5 and slot.bar.made == "StatusBar")
    -- which windows cover the display (center 0, up to 300 to each side) per
    -- stack count: one more each time, at full stacks only the last one
    local windows = {}
    for _, f in ipairs(made) do if f.clips then windows[#windows + 1] = f end end
    assert(#windows == 5)
    for count = 0, 5 do
        local fill = slot.bar.x - slot.bar.w + slot.bar.w * count / 5
        for i, w in ipairs(windows) do
            local right = fill + w.x
            local left = right - w.w
            local want = count == 5 and i == 5 or count < 5 and i <= count
            assert(want and left <= -300 and right >= 300 or not want and (left >= 300 or right <= -300),
                ("window %d at %d stacks"):format(i, count))
        end
    end
    local holder
    for _, f in ipairs(made) do if f.made == "Frame" and not holder then holder = f end end
    assert(holder:GetAlpha() == 0, "invisible until it is needed")
    Stacks.Show(true)
    assert(holder:GetAlpha() == 1)
    Stacks.SetIDs({ 7 })
    assert(slot.ids[7], "other spell IDs")
    Stacks.SetEnabled(false)
    -- out of combat the display learns the ID of the buff on this client
    ns.CombatUI.UpdateMaelstrom()
    assert(ns.db.maelstromSpell == 999123, "buff ID remembered")
    assert(ns.CombatUI.Report():find("read name"), ns.CombatUI.Report())
    secret = true
    ns.CombatUI.UpdateMaelstrom() -- must not raise an error
    _G.CreateFrame = create
    _G.C_XMLUtil, _G.C_Secrets, _G.C_UnitAuras = nil, nil, nil
end
panel.tabs[7].scripts.OnClick(panel.tabs[7])
panel.rangeGray.scripts.OnClick(panel.rangeGray)
panel.maelstromShow.checked = false
panel.maelstromShow.scripts.OnClick(panel.maelstromShow)
panel.shockShow.checked = false
panel.shockShow.scripts.OnClick(panel.shockShow)
assert(not maelstrom.shown and not shockBar.shown, "both off again")
panel.tabs[9].scripts.OnClick(panel.tabs[9])
-- language: the same setting as /totemruf language
panel.languageButtons[3].scripts.OnClick(panel.languageButtons[3])
assert(ns.db.language == "enUS", "language chosen in the window")
panel.languageButtons[1].scripts.OnClick(panel.languageButtons[1])
assert(ns.db.language == "auto")

-- size, font, scroll bar on the (taller) page Bar
for _, pg in ipairs(panel.pages) do pg.scroll.h = 570 end -- visible area of a page
panel.tabs[3].scripts.OnClick(panel.tabs[3])
assert(panel.pages[3].scrollBar.shown, "page Bar scrolls")
panel.tabs[1].scripts.OnClick(panel.tabs[1])
assert(not panel.pages[1].scrollBar.shown, "start page fits")
panel.windowScale.scripts.OnValueChanged(panel.windowScale, 110)
assert(math.abs(ns.db.optionsScale - 1.1) < 1e-9 and math.abs((panel.scale or 1) - 1) < 1e-9, "no scaling while dragging")
panel.windowScale.scripts.OnMouseUp(panel.windowScale)
assert(math.abs(panel.scale - 1.1) < 1e-9, "window size applied on release")
panel.fontButtons[2].scripts.OnClick(panel.fontButtons[2])
assert(ns.db.optionsFont == "friz", "font chosen")
panel.fontButtons[1].scripts.OnClick(panel.fontButtons[1])
panel.windowScale.scripts.OnValueChanged(panel.windowScale, 100)
panel.windowScale.scripts.OnMouseUp(panel.windowScale)

-- bar size and spacing
panel.barScale.scripts.OnValueChanged(panel.barScale, 80)
assert(math.abs(ns.db.barScale - 0.8) < 1e-9, "bar size")
panel.barGap.scripts.OnValueChanged(panel.barGap, 2)
assert(ns.db.barGap == 2, "bar spacing")
panel.barGap.scripts.OnValueChanged(panel.barGap, 6)
panel.barScale.scripts.OnValueChanged(panel.barScale, 100)

-- bar set names option
panel.barSetNames.checked = false
panel.barSetNames.scripts.OnClick(panel.barSetNames)
assert(ns.db.barSetNames == false)
panel.barSetNames.checked = true
panel.barSetNames.scripts.OnClick(panel.barSetNames)
assert(ns.db.barSetNames == true)

-- bar visibility: hide / fade / always
local fadeButton = panel.barVisibilityButtons[2]
fadeButton.scripts.OnClick(fadeButton)
assert(ns.db.rowVisibility == "fade" and panel.barVisibilityButtons.value == "fade", "fade chosen")
assert(frames.TotemrufBar == nil or true)
for i = 1, 400 do Tick() end -- idle rows fade without errors
-- bar theme: an open row fades and closes after a few idle seconds
ns.db.theme = "bar"; ns.ApplyTheme()
local barFrame = ns.Bar.GetFrame()
barFrame:Show()
ns.Bar.OpenRow(1)
assert(barFrame.attrs.open, "row open")
assert(barFrame.attrs["keep-row"] == true, "secure part keeps the row after casting")
for i = 1, 600 do Tick() end
assert(barFrame.attrs.open == nil, "faded row closed")
-- bar logo off: the bar gets narrower and cannot stay collapsed
local withLogo = barFrame.attrs["full-width"]
panel.barLogo.checked = false
panel.barLogo.scripts.OnClick(panel.barLogo)
assert(ns.db.barLogo == false)
assert(barFrame.attrs["full-width"] < withLogo, "narrower without the logo")
assert(barFrame.attrs["collapsed-width"] == barFrame.attrs["full-width"], "no collapsing without the logo")
panel.barLogo.checked = true
panel.barLogo.scripts.OnClick(panel.barLogo)
assert(barFrame.attrs["full-width"] == withLogo)
-- vertical bar: rows beside the column, the name below the totems
panel.orientationButtons[2].scripts.OnClick(panel.orientationButtons[2])
assert(ns.db.barOrientation == "vertical", "vertical chosen")
assert(barFrame.attrs["full-height"] > barFrame.attrs["full-width"], "column is taller than wide")
panel.rowSideButtons[2].scripts.OnClick(panel.rowSideButtons[2])
assert(ns.db.barRowSide == "left")
panel.rowSideButtons[1].scripts.OnClick(panel.rowSideButtons[1])
panel.orientationButtons[1].scripts.OnClick(panel.orientationButtons[1])
assert(ns.db.barOrientation == "horizontal")
assert(barFrame.attrs["full-width"] > barFrame.attrs["full-height"])
-- one-row bar ("pages"): one page with a fixed width, paging by the arrows
local rowsWidth = barFrame.attrs["full-width"]
panel.layoutButtons[2].scripts.OnClick(panel.layoutButtons[2])
assert(ns.db.barLayout == "pages", "one-row layout chosen")
assert(barFrame.attrs.pager == true and barFrame.attrs["page-n"] == 4, "four element pages")
assert(barFrame.attrs.page == 1 and barFrame.attrs.open, "first page shown")
assert(barFrame.attrs["full-width"] ~= rowsWidth, "own layout")
local pagedWidth = barFrame.attrs["full-width"]
SlashCmdList.TOTEMRUF("") -- options closed and opened again keep the layout
SlashCmdList.TOTEMRUF("")
panel.orientationButtons[2].scripts.OnClick(panel.orientationButtons[2])
assert(barFrame.attrs["full-height"] > barFrame.attrs["full-width"], "vertical one-row bar")
assert(not panel.rowSideButtons.block.shown, "no row side for the one-row bar")
panel.orientationButtons[1].scripts.OnClick(panel.orientationButtons[1])
assert(barFrame.attrs["full-width"] == pagedWidth, "fixed width")
panel.layoutButtons[3].scripts.OnClick(panel.layoutButtons[3])
assert(ns.db.barLayout == "compact" and barFrame.attrs.pager == nil, "compact layout chosen")
assert(barFrame.attrs["hover-open"] == true, "compact rows open on hover")
assert(barFrame.attrs["full-height"] < 2 * 10 + 40 + 14, "compact: no names below the tiles")
ns.Bar.UpdateTimers()
ns.TotemRange.Update()
assert(type(ns.TotemRange.Report()) == "string")
panel.rangeGray.scripts.OnClick(panel.rangeGray)
panel.layoutButtons[1].scripts.OnClick(panel.layoutButtons[1])
assert(ns.db.barLayout == "rows" and barFrame.attrs.pager == nil, "back to tiles with rows")
assert(barFrame.attrs["hover-open"] == nil)
-- style "dark" for ring and bar, and back to bronze
panel.styleButtons[2].scripts.OnClick(panel.styleButtons[2])
assert(ns.db.style == "dark", "dark style chosen")
panel.plainDark.checked = true
panel.plainDark.scripts.OnClick(panel.plainDark)
assert(ns.db.plainDark == true, "no border chosen")
panel.plainDark.checked = false
panel.plainDark.scripts.OnClick(panel.plainDark)
assert(ns.db.plainDark == false)
-- style "night" for ring and bar; the window always wears the night look
assert(ns.Skin.IsNight() and panel.bg.texture:find("Panel%-Night"), "window in the night look")
panel.styleButtons[3].scripts.OnClick(panel.styleButtons[3])
assert(ns.db.style == "night", "night style chosen")
panel.plainDark.checked = true
panel.plainDark.scripts.OnClick(panel.plainDark)
assert(ns.db.plainDark == true, "no border also for night")
panel.plainDark.checked = false
panel.plainDark.scripts.OnClick(panel.plainDark)
panel.styleButtons[1].scripts.OnClick(panel.styleButtons[1])
assert(ns.db.style == "bronze")
assert(ns.Skin.IsNight(), "window keeps the night look")
-- the open looks: every bar layout, every compact place, standing totems
for look, key in ipairs({ "native", "mist", "frame" }) do
    panel.styleButtons[look + 3].scripts.OnClick(panel.styleButtons[look + 3])
    assert(ns.Looks.CurrentPreset(ns.db) == key and panel.styleButtons.value == key, "look " .. key)
    assert(ns.db.style ~= "bronze" and ns.db.style == ns.db.barStyle)
    for _, layout in ipairs(panel.layoutButtons) do
        layout.scripts.OnClick(layout)
        for _, spot in ipairs(panel.compactPlace) do
            spot.scripts.OnClick(spot)
            for _ = 1, 20 do Tick() end
            ns.Bar.UpdateTimers()
        end
    end
    assert(ns.db.barLayout == "compact" and ns.db.compactPlace == "player")
    assert(not panel.orientationButtons.block.shown, "no direction at the player frame")
    assert(ns.Ring.SetEditMode(true) and ns.Bar.IsEditing(), "edit mode at the player frame")
    assert(ns.Bar.SavePosition(ns.Bar.Offset()) and ns.db.barDockOffset.x == 0)
    ns.Ring.SetEditMode(false)
    panel.compactPlace[2].scripts.OnClick(panel.compactPlace[2])
    assert(ns.Bar.SavePosition(-150, 12) and ns.db.barArcPosition.x == -150, "the arc keeps its own position")
end
panel.barStyle[1].scripts.OnClick(panel.barStyle[1])
assert(ns.db.barStyle == "bronze" and ns.db.style == "native" and ns.Looks.CurrentPreset(ns.db) == nil, "own mix")
panel.layoutButtons[1].scripts.OnClick(panel.layoutButtons[1])
-- the ring in every style and view, hovered
ns.db.theme = "runes"; ns.ApplyTheme()
for _, button in ipairs(panel.ringStyle) do
    button.scripts.OnClick(button)
    for _, view in ipairs({ "element", "totem", "setchoice", "set" }) do
        ring:SetAttribute("element", "fire"); ring:SetAttribute("set", 1); ring:SetAttribute("view", view)
        for _ = 1, 15 do Tick() end
    end
end
assert(ns.db.style == "mist")
ring:SetAttribute("view", "closed"); ring:SetAttribute("set", nil); ring:SetAttribute("element", nil)
Tick()
ns.db.theme = "bar"; ns.ApplyTheme()
panel.styleButtons[1].scripts.OnClick(panel.styleButtons[1])
assert(ns.db.style == "bronze" and ns.db.barStyle == "bronze" and ns.db.maelstromForm ~= "arc", "back to bronze")
assert(barFrame.attrs["full-width"] == rowsWidth)
-- switching to "keep open" shows the row of the active set at once
local keepSet = ns.Sets.New("Keep")
ns.Sets.AddTotem(keepSet, "searing", nil, ns.Catalog)
ns.charDB.sets = { keepSet }; ns.charDB.displayMode = "sets"; ns.charDB.activeSet = 1
panel.tabs[3].scripts.OnClick(panel.tabs[3])
panel.barShowButtons[3].scripts.OnClick(panel.barShowButtons[3])
assert(ns.db.barAlwaysShow == true and ns.db.alwaysShow ~= true, "bar has its own always-show")
panel.barShowButtons[2].scripts.OnClick(panel.barShowButtons[2])
assert(ns.db.barAlwaysShow == true and ns.db.barHover == true, "bar on mouseover")
for i = 1, 60 do Tick() end
assert(barFrame.alpha ~= nil and barFrame.alpha < 0.5, "resting bar fades out on mouseover mode")
barFrame.attrs.open = "set1"; barFrame.alpha = 1
for i = 1, 120 do Tick() end
assert(barFrame.alpha < 0.5, "an open row does not keep the bar visible on mouseover mode")
barFrame.attrs.open = nil
panel.barShowButtons[3].scripts.OnClick(panel.barShowButtons[3])
assert(ns.db.barHover == false)
panel.barVisibilityButtons[1].scripts.OnClick(panel.barVisibilityButtons[1])
assert(barFrame.attrs.open == nil, "close: no row")
panel.barVisibilityButtons[3].scripts.OnClick(panel.barVisibilityButtons[3])
assert(barFrame.attrs.open == "set1", "keep open: active set row shown")
panel.barVisibilityButtons[1].scripts.OnClick(panel.barVisibilityButtons[1])
ns.db.barAlwaysShow = false; ns.charDB.sets = {}; ns.charDB.activeSet = 0; ns.charDB.displayMode = "classic"
ns.db.theme = "runes"; ns.ApplyTheme()
panel.barVisibilityButtons[3].scripts.OnClick(panel.barVisibilityButtons[3])
assert(ns.db.rowVisibility == "keep")
panel.barVisibilityButtons[1].scripts.OnClick(panel.barVisibilityButtons[1])
assert(ns.db.rowVisibility == "close")
Tick()

-- Profiles page
panel.tabs[6].scripts.OnClick(panel.tabs[6])
local pp = panel.pages[6]
assert(pp.shown, "profiles page shown")
pp.new.scripts.OnClick(pp.new)
assert(ns.ProfileName() == "Neues Profil", ns.ProfileName())
assert(#ns.charDB.sets == 4, "new profile has the recommended sets")
ns.db.theme = "bar"
assert(TotemrufDB.profiles["Neues Profil"].theme == "bar" and TotemrufDB.profiles.Standard.theme ~= "bar", "theme per profile")
pp.name.text = "Gilde"
pp.rename.scripts.OnClick(pp.rename)
assert(ns.ProfileName() == "Gilde" and TotemrufCharDB.profile == "Gilde")
pp.export.scripts.OnClick(pp.export)
local exported = pp.share.text
assert(exported:find("^TOTEMRUF1:"), "export text")
pp.delete.scripts.OnClick(pp.delete)
assert(ns.ProfileName() == "Gilde", "first click only asks")
pp.delete.scripts.OnClick(pp.delete)
assert(ns.ProfileName() == "Standard" and not TotemrufDB.profiles.Gilde, "deleted, back to Standard")
assert(ns.db.theme ~= "bar", "standard theme back")
pp.share.text = exported
pp.share.scripts.OnTextChanged(pp.share, true)
pp.import.scripts.OnClick(pp.import)
assert(ns.ProfileName() == "Gilde" and ns.db.theme == "bar", "imported as new profile")
pp.share.text = "Unsinn"
pp.share.scripts.OnTextChanged(pp.share, true)
assert(pp.preview.text == ns.L.PROFILE_ERR_prefix)
ns.SelectProfile("Standard")
ns.OptionsProfiles.Refresh()
assert(ns.ProfileName() == "Standard")
panel.tabs[1].scripts.OnClick(panel.tabs[1])

panel.scripts.OnHide(panel)
SlashCmdList.TOTEMRUF("sprache de")
assert(ns.L.ELEMENT_EARTH == "Erde")
SlashCmdList.TOTEMRUF("sprache en")
assert(ns.L.ELEMENT_EARTH == "Earth")
SlashCmdList.TOTEMRUF("info")

OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
OnEvent(eventFrame, "DISPLAY_SIZE_CHANGED")

print = _G.print
io.write(table.concat(printed, "\n"), "\n")
io.write("client smoke test passed\n")
