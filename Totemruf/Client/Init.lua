-- Client/Init.lua
-- Game binding and glue: saved variables, profiles, events, slash commands.
--
-- Load flow: ADDON_LOADED prepares TotemrufDB/TotemrufCharDB and the active
-- profile; ns.db / ns.charDB are proxies that route profile fields to the
-- active profile (ProfileProxy). PLAYER_LOGIN builds the rings from the
-- catalog and the spellbook (RebuildTotems), applies the design and the
-- position. Later events keep everything up to date (spells learned, combat
-- ended, bindings changed, zone changed, totems placed).
--
-- Combat: secure frames may not change in combat. Every change that touches
-- them goes through Ring's deferral and is applied after the fight
-- (PLAYER_REGEN_ENABLED -> Ring.FlushPending). Values the client hands out as
-- "secret" in combat are never compared (see Secret).
local ADDON, ns = ...

local ProfileProxy -- defined below
--- Chat output with the Totemruf prefix.
--- True when the player's character is a shaman (Totemruf is inactive on
--- every other class).
---@return boolean
local function IsShaman()
    local _, class = UnitClass("player")
    return class == "SHAMAN"
end
ns.IsShaman = IsShaman

--- Saves the key bindings as character-specific bindings, so Totemruf keys
--- of a shaman never occupy keys on the player's other characters. The
--- first call switches the character to its own binding set (WoW copies the
--- account bindings once), like Blizzard's "Character Specific Key Bindings".
function ns.SaveTotemrufBindings()
    SaveBindings(CHARACTER_BINDINGS or 2)
end

local function Print(...)
    print("|cffd8a64aTotemruf|r:", ...)
end
ns.Print = Print

--- Icon of a spell (modern and legacy API).
---@param spellID integer|nil
---@return any
local function ResolveIcon(spellID)
    if not spellID then return nil end
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(spellID) end
    return GetSpellTexture(spellID)
end
ns.ResolveIcon = ResolveIcon

--- Builds the rings from the catalog; the learned status comes from the
--- spellbook. Deferred until after combat when secure frames are affected.
---@return table<string, TotemrufSlot[]> byElement
---@return string[] unmatched
local function RebuildTotems()
    local learned = {}
    for _, totem in ipairs(ns.SpellBook.ScanTotems()) do learned[totem.name] = totem end
    local byElement, unmatched, utility = ns.Catalog.Build(ns.SpellBook.GetSpellName, ResolveIcon, learned)
    ns.utility = utility
    ns.Sets.CallSpellKnown = function()
        for _, u in ipairs(ns.utility or {}) do
            if u.key == "call_of_the_elements" then return u.status == "ready" end
        end
        return false
    end
    ns.catalogByElement = byElement
    if not ns.Ring.SetTotems(byElement, utility, ns.charDB.sets) then
        ns.Print(ns.L.MSG_SPELLS_AFTER_COMBAT)
    end
    return byElement, unmatched
end
ns.RebuildTotems = RebuildTotems

--- Applies design (ring/bar), "always show" and the totem row mode, then
--- rebuilds the content.
---@return boolean ok false in combat (applied after the fight)
function ns.ApplyTheme()
    ns.Bar.SetRowMode(ns.db.rowVisibility)
    local kind = ns.Themes.Get(ns.db.theme).kind or "ring"
    -- each design has its own "always show"
    local persistent
    if kind == "bar" then persistent = ns.db.barAlwaysShow else persistent = ns.db.alwaysShow end
    local ok = ns.Ring.Configure(kind, persistent and true or false)
    RebuildTotems() -- set keys and bar groups depend on theme and display mode
    ns.Ring.Refresh()
    -- "keep open": the row of the active set is shown right away
    if ok and ns.db.rowVisibility == "keep" and ns.charDB.displayMode == "sets" and (ns.charDB.activeSet or 0) > 0 then
        ns.Bar.OpenRow(ns.charDB.activeSet)
    end
    return ok
end

--- True for values the client hands out as "secret" (in combat); addon
--- code must never compare or test them.
---@param value any
---@return boolean
local function Secret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end
ns.Secret = Secret

-- Active totems per element: active[elementKey] = { name, start, duration, icon }.
-- Readable client values are used directly; in combat they are secret, then
-- the tracker (cast events + learned durations) answers instead.
local tracker
--- Standing totems by element. Readable client values are used directly;
--- in combat they are secret and the tracker (cast events + learned
--- durations) answers instead.
---@return table<string, TotemrufTotemInfo>
function ns.ActiveTotems()
    tracker = tracker or ns.Timers.NewTracker(ns.db.totemDurations)
    if GetTotemInfo then
        for slot in pairs(ns.Timers.SLOT_ELEMENT) do
            local have, name, start, duration, icon = GetTotemInfo(slot)
            if not (Secret(have) or Secret(name) or Secret(start) or Secret(duration)) then
                ns.Timers.Observe(tracker, slot, have and name or nil, start, duration, icon)
            end
        end
    end
    return ns.Timers.Active(tracker, GetTime())
end

--- A successful cast of the player keeps the tracker up to date in combat
--- (a placed totem, or Totemic Recall clearing all).
---@param spellID integer|nil
local function TrackCast(spellID)
    if not spellID or Secret(spellID) then return end
    local name = ns.SpellBook.GetSpellName(spellID)
    if not name or Secret(name) then return end
    tracker = tracker or ns.Timers.NewTracker(ns.db.totemDurations)
    for _, u in ipairs(ns.utility or {}) do
        if u.key == "totemic_recall" and u.name == name then
            ns.Timers.Clear(tracker)
            return
        end
    end
    local base = ns.Timers.BaseName(name)
    for elementKey, slots in pairs(ns.catalogByElement or {}) do
        for _, slot in ipairs(slots) do
            if slot.name == base then
                ns.Timers.Placed(tracker, ns.Sets.TOTEM_SLOT[elementKey], base, slot.icon, GetTime())
                return
            end
        end
    end
end

-- Blizzard's totem bar: hidden by moving it into a hidden parent (out of
-- combat). It keeps working, e.g. for Call of the Elements.
local totemBarHider = CreateFrame("Frame")
totemBarHider:Hide()
local totemBarParent, totemBarPending

--- Hides or shows Blizzard's totem bar by moving it into a hidden parent.
--- It keeps working (Call of the Elements). Out of combat only.
---@return boolean ok false in combat (applied after the fight)
function ns.ApplyBlizzardTotemBar()
    local bar = MultiCastActionBarFrame
    if not bar then return true end
    if InCombatLockdown() then
        totemBarPending = true
        return false
    end
    totemBarPending = nil
    if ns.db.hideBlizzardTotemBar then
        if bar:GetParent() ~= totemBarHider then
            totemBarParent = bar:GetParent()
            bar:SetParent(totemBarHider)
        end
    elseif totemBarParent and bar:GetParent() == totemBarHider then
        bar:SetParent(totemBarParent)
    end
    return true
end

--- Name of the active set.
---@return string|nil
function ns.ActiveSetName()
    local set = ns.charDB.sets[ns.charDB.activeSet]
    return set and set.name
end

--- Makes a set active (by hand or by situation): rebuilds the secure keys,
--- tells the player and shows the new set in ring and bar.
---@param index integer|nil 0/nil = none
---@param silent? boolean no chat/screen message
function ns.SetActiveSet(index, silent)
    index = ns.Sets.ValidActive(ns.charDB.sets, index) or 0
    if index == ns.charDB.activeSet then return end
    ns.charDB.activeSet = index
    RebuildTotems()
    if not silent then
        local name = ns.ActiveSetName() or "-"
        local text = ns.L.MSG_ACTIVE_SET:format(name) .. (InCombatLockdown() and (" " .. ns.L.MSG_AFTER_COMBAT) or "")
        Print(text)
        ns.ScreenMessage(text)
    end
    if ns.OptionsSets then ns.OptionsSets.RefreshSets() end
    ns.Ring.ShowSet(index)
    if ns.charDB.displayMode == "sets" then ns.Ring.FlashSet(index) end
end

--- Takes over a switch made by the secure keys "next/previous set" (also
--- in combat; the secure code already switched the keys).
---@param index integer
function ns.OnSecureActiveSet(index)
    if type(index) ~= "number" or index == ns.charDB.activeSet then return end
    ns.charDB.activeSet = index
    local text = ns.L.MSG_ACTIVE_SET:format(ns.ActiveSetName() or "-")
    Print(text)
    ns.ScreenMessage(text)
    if ns.OptionsSets then ns.OptionsSets.RefreshSets() end
    if ns.charDB.displayMode == "sets" then ns.Ring.FlashSet(index) end
end

--- Moves keys of the former plain "next/previous set" bindings to the
--- secure cycle keys (one-time migration, out of combat).
local function MigrateCycleBindings()
    if InCombatLockdown() then return end
    local moved
    for old, new in pairs({ TOTEMRUF_NEXT_SET = "CLICK TotemrufNextSetButton:LeftButton", TOTEMRUF_PREVIOUS_SET = "CLICK TotemrufPrevSetButton:LeftButton" }) do
        for _, key in ipairs({ GetBindingKey(old) }) do
            SetBinding(key, new)
            moved = true
        end
    end
    if moved then ns.SaveTotemrufBindings() end
end

-- Automatic switch: the first set marked for the current situation. Only
-- when the situation changes (world -> dungeon ...), so a set chosen by hand
-- stays active while moving between zones of the same kind; `force` applies
-- it right away (after changing the "active in" marks).
local lastSituation
--- Automatic switch: activates the first set marked for the current
--- situation. Only when the situation changes (world -> dungeon ...), so a
--- set chosen by hand stays active while moving between zones of the same
--- kind.
---@param force? boolean apply right away (after changing the "active in" marks)
local function ApplySituation(force)
    local _, instanceType = IsInInstance()
    local situation = ns.Sets.SituationFor(instanceType)
    if situation == lastSituation and not force then return end
    lastSituation = situation
    if not ns.charDB.autoSwitch then return end
    local index = ns.Sets.ForSituation(ns.charDB.sets, situation)
    if index then ns.SetActiveSet(index) end
end
ns.ApplySituation = ApplySituation

--- Short message in the middle of the screen (Blizzard's error/info frame).
---@param text string
function ns.ScreenMessage(text)
    if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(text, 1, 0.82, 0) end
end

--- Why a set key does nothing, for a message after pressing it.
---@param index integer set index
---@return string|nil problem nil when the key works
function ns.SetKeyProblem(index)
    local set = ns.charDB.sets[index]
    if not set then return ns.L.MSG_NO_ACTIVE end
    local resolved = ns.Ring.GetSets()[index]
    local slots = resolved and resolved.slots or {}
    local ready = 0
    for _, slot in ipairs(slots) do if slot.status == "ready" then ready = ready + 1 end end
    if ready == 0 then return ns.L.MSG_SET_NOTHING:format(set.name) end
    if set.behavior == "call" then
        if not ns.Sets.CallSpellKnown() then return ns.L.SETS_CALL_MISSING end
        if not next(ns.Sets.CallSlots(slots)) then return ns.L.MSG_SET_NO_CALL:format(set.name) end
    end
    if set.behavior == "ring" and ns.Ring.GetMode() == "bar" and ns.charDB.displayMode ~= "sets" then
        return ns.L.MSG_SET_RING_BAR:format(set.name)
    end
end

--- Settings table that sends the profile fields (Profiles.KEYS) to the
--- active profile and everything else to the raw saved table.
---@param raw table TotemrufDB or TotemrufCharDB
---@return table proxy
ProfileProxy = function(raw)
    return setmetatable({}, {
        __index = function(_, key)
            if ns.Profiles.KEYS[key] then return ns.profile[key] end
            return raw[key]
        end,
        __newindex = function(_, key, value)
            if ns.Profiles.KEYS[key] then ns.profile[key] = value else raw[key] = value end
        end,
    })
end

-- Diagnostics ---------------------------------------------------------------------

--- Visibility of ring or bar as one word: "key" | "hover" | "always".
local function VisibilityWord(always, hover)
    if not always then return "key" end
    return hover and "hover" or "always"
end

--- Keys of a binding action as text ("-" when unbound).
local function KeysOf(action)
    local keys = { GetBindingKey(action) }
    return #keys > 0 and table.concat(keys, " / ") or "-"
end

--- Totemruf version from the TOC ("?" when the client cannot tell).
---@return string
function ns.Version()
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return tostring(getMeta and getMeta(ADDON, "Version") or "?")
end

--- "/totemruf info" and the settings button "Help": everything a bug report
--- needs, in plain English so the author can read reports from every
--- locale. Players copy it from the chat.
function ns.PrintInfo()
    local version, build, _, interface = GetBuildInfo()
    Print(("version %s | client %s, build %s, interface %s, project %s, locale %s, language %s"):format(
        ns.Version(), tostring(version), tostring(build), tostring(interface),
        tostring(WOW_PROJECT_ID), tostring(GetLocale()), tostring(ns.db.language)))
    local sets = ns.charDB.sets or {}
    local behaviors = {}
    for i, set in ipairs(sets) do behaviors[#behaviors + 1] = i .. "=" .. tostring(set.behavior) end
    Print(("design %s, mode %s, profile \"%s\", active set %s, auto switch %s, sets: %s"):format(
        tostring(ns.db.theme), tostring(ns.charDB.displayMode), tostring(ns.ProfileName()),
        tostring(ns.charDB.activeSet), ns.charDB.autoSwitch and "on" or "off",
        #behaviors > 0 and table.concat(behaviors, ", ") or "none"))
    Print(("ring %s, after placing %s | bar %s, totem row %s | ranks %s, timers %s"):format(
        VisibilityWord(ns.db.alwaysShow, ns.db.ringHover), tostring(ns.db.afterCast),
        VisibilityWord(ns.db.barAlwaysShow, ns.db.barHover), tostring(ns.db.rowVisibility),
        ns.db.showRanks and "on" or "off", ns.db.showTimers and "on" or "off"))
    Print(("keys: open %s, active set %s | combat %s, debug %s"):format(
        KeysOf("CLICK TotemrufSelectButton:LeftButton"), KeysOf("CLICK TotemrufActiveSetButton:LeftButton"),
        InCombatLockdown() and "yes" or "no", ns.db.debug and "on" or "off"))
    Print("range: " .. ns.TotemRange.Report())
    Print("maelstrom: " .. ns.CombatUI.Report())
end

-- Profiles ------------------------------------------------------------------------

--- Name of this character's profile.
---@return string
function ns.ProfileName()
    return TotemrufCharDB.profile
end

--- All profile names, the standard profile first.
---@return string[]
function ns.ProfileList()
    return ns.Profiles.Names(TotemrufDB.profiles)
end

--- Applies the active profile everywhere (design, totem bar, bindings, settings window).
local function ApplyProfile()
    if ns.charDB.autoSwitch and ns.ApplySituation then ns.ApplySituation(true) end
    ns.ApplyTheme()
    ns.ApplyBlizzardTotemBar()
    ns.Ring.UpdateBindingNames()
    if ns.Options and ns.Options.RefreshAll then ns.Options.RefreshAll() end
end

--- Switches this character to another profile (out of combat).
---@param name string
---@return boolean ok
---@return string|nil reason "combat" | "missing"
function ns.SelectProfile(name)
    if InCombatLockdown() then return false, "combat" end
    if not TotemrufDB.profiles[name] then return false, "missing" end
    TotemrufCharDB.profile = name
    ns.profile = TotemrufDB.profiles[name]
    ApplyProfile()
    return true
end

--- Creates and selects a new profile: recommended sets with the current
--- options, or a copy of the current profile.
---@param copyCurrent boolean
---@return boolean ok
---@return string|nil reason
function ns.NewProfile(copyCurrent)
    if ns.Profiles.Count(TotemrufDB.profiles) >= ns.Profiles.MAX then return false, "full" end
    local name, profile
    if copyCurrent then
        name = ns.Profiles.UniqueName(TotemrufDB.profiles, ns.ProfileName())
        profile = ns.Profiles.Copy(ns.profile)
    else
        name = ns.Profiles.UniqueName(TotemrufDB.profiles, ns.L.PROFILE_NEW_NAME)
        profile = ns.Profiles.Recommended(ns.Catalog, ns.profile)
    end
    TotemrufDB.profiles[name] = ns.Profiles.Normalize(profile, ns.Catalog, ns.Themes)
    return ns.SelectProfile(name)
end

--- Renames the active profile.
---@param new string
---@return boolean ok
---@return string|nil reason
function ns.RenameProfile(new)
    local name, reason = ns.Profiles.Rename(TotemrufDB, ns.ProfileName(), new)
    if not name then return false, reason end
    TotemrufCharDB.profile = name
    ApplyProfile()
    return true
end

--- Deletes the active profile and selects the standard profile.
---@return boolean ok
---@return string|nil reason "standard" | "combat"
function ns.DeleteProfile()
    local name = ns.ProfileName()
    if name == ns.Profiles.DEFAULT_NAME then return false, "standard" end
    if InCombatLockdown() then return false, "combat" end
    TotemrufDB.profiles[name] = nil
    return ns.SelectProfile(ns.Profiles.DEFAULT_NAME)
end

--- Replaces the sets of the active profile with the recommended ones.
---@return boolean ok
---@return string|nil reason
function ns.LoadRecommendedSets()
    if InCombatLockdown() then return false, "combat" end
    local recommended = ns.Profiles.Recommended(ns.Catalog, ns.profile)
    ns.profile.sets, ns.profile.activeSet = recommended.sets, recommended.activeSet
    ApplyProfile()
    return true
end

--- Export text of the active profile, wrapped every 64 characters.
---@return string
function ns.ExportProfile()
    local text = ns.Profiles.Export(ns.profile, ns.ProfileName())
    -- line breaks every 64 characters, so chat and forums do not cut it
    local prefix = ns.Profiles.EXPORT_PREFIX
    local body = text:sub(#prefix + 1)
    local lines = { prefix }
    for i = 1, #body, 64 do lines[#lines + 1] = body:sub(i, i + 63) end
    return table.concat(lines, "\n")
end

--- Checks an import text without changing anything.
---@param text string
---@return table|nil profile
---@return string|nil nameOrReason
function ns.CheckImport(text)
    return ns.Profiles.Import(text, ns.Catalog, ns.Themes)
end

--- Imports a profile text as a new profile and selects it.
---@param text string
---@return boolean ok
---@return string|nil nameOrReason the new profile name, or the reason
function ns.ImportProfile(text)
    if InCombatLockdown() then return false, "combat" end
    if ns.Profiles.Count(TotemrufDB.profiles) >= ns.Profiles.MAX then return false, "full" end
    local profile, name = ns.CheckImport(text)
    if not profile then return false, name end
    name = ns.Profiles.UniqueName(TotemrufDB.profiles, name or ns.L.PROFILE_IMPORT_NAME)
    TotemrufDB.profiles[name] = profile
    ns.SelectProfile(name)
    return true, name
end

--- Element names accepted by "/totemruf preview" (German and English).
local PREVIEW_ELEMENTS = { erde = "earth", earth = "earth", wasser = "water", water = "water",
    luft = "air", air = "air", feuer = "fire", fire = "fire" }

--- Last cast attempt through Totemruf, to tell an attempt from a confirmed cast.
local lastAttempt

--- Remembers a cast attempt ("Name" or "Name(Rank 2)"); the success event
--- confirms it (call animation, debug output).
---@param spell string
function ns.NoteAttempt(spell)
    lastAttempt = { name = (spell:gsub("%(.-%)$", "")), time = GetTime() }
end

--- Result of a secure ring/bar click, reported by Ring's watcher
--- ("cast:<spell>", "set", "blocked:<status>", ...).
---@param result string
function ns.OnRingResult(result)
    local spell = result:match("^cast:(.+)$")
    if spell then ns.NoteAttempt(spell) end
    if result == "set" and IsShiftKeyDown() then ns.SetActiveSet(ns.Ring.GetCurrentSet()) end
    if ns.db and ns.db.debug then
        Print(("Result: %s%s"):format(result, InCombatLockdown() and " (in combat)" or ""))
    end
end

-- Events --------------------------------------------------------------------------
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("SPELLS_CHANGED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
frame:RegisterEvent("UI_SCALE_CHANGED")
frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
frame:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
frame:RegisterEvent("ADDON_ACTION_BLOCKED")
frame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
frame:RegisterEvent("UI_ERROR_MESSAGE")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("UPDATE_BINDINGS")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
frame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
frame:RegisterEvent("SPELL_UPDATE_USABLE")
frame:SetScript("OnEvent", function(self, event, arg1, arg2, spellID)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        TotemrufDB = ns.Settings.PrepareAccount(TotemrufDB, ns.Themes)
        TotemrufCharDB = ns.Settings.PrepareCharacter(TotemrufCharDB)
        local characterName = UnitName and UnitName("player")
        ns.profile = ns.Profiles.Setup(TotemrufDB, TotemrufCharDB, ns.Catalog, ns.Themes, characterName)
        -- ns.db / ns.charDB: profile fields go to the active profile, the rest
        -- (size, position, minimap, language ...) to the account / character.
        ns.db, ns.charDB = ProfileProxy(TotemrufDB), ProfileProxy(TotemrufCharDB)
        ns.SetLanguage(ns.db.language)
        ns.Ring.UpdateBindingNames()
    elseif event == "PLAYER_LOGIN" then
        -- other classes: stay silent and create nothing (no frames, no minimap)
        if not IsShaman() then
            ns.inactive = true
            return
        end
        ns.Ring.Create()
        ns.Ring.ApplyPosition(ns.db)
        RebuildTotems()
        ns.ApplyTheme()
        ns.MinimapButton.Apply()
        ns.ApplyBlizzardTotemBar()
        ns.CombatUI.Apply()
        MigrateCycleBindings()
        -- first start: tell the player where everything is (once)
        if not TotemrufDB.welcomed then
            Print(ns.L.MSG_WELCOME)
            TotemrufDB.welcomed = true
        end
        ns.ready = true
    elseif not ns.ready then
        return
    elseif event == "SPELLS_CHANGED" then
        RebuildTotems()
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.Ring.FlushPending()
        if totemBarPending then ns.ApplyBlizzardTotemBar() end
    elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        ns.Ring.ApplyPosition(ns.db)
    elseif event == "UPDATE_BINDINGS" then
        ns.Ring.Refresh()
        ns.Bar.UpdateHotkeys()
        ns.Ring.UpdateBindingNames()
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        ApplySituation()
    elseif event == "SPELL_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_USABLE" then
        if ns.Ring.GetMode() == "bar" then ns.Bar.UpdateState() end
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if arg1 == ADDON then
            Print(("|cffff4040Action blocked|r (%s): %s%s"):format(event, tostring(arg2), InCombatLockdown() and " - in combat" or ""))
        end
    elseif event == "UI_ERROR_MESSAGE" then
        if ns.db.debug and lastAttempt and GetTime() - lastAttempt.time < 2 and not Secret(arg2) then
            Print("Game message: " .. tostring(arg2))
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_SPELLCAST_FAILED" then
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            TrackCast(spellID)
            ns.Bar.Touch() -- a fading totem row waits again
        end
        if not lastAttempt or Secret(spellID) then return end
        local name = ns.SpellBook.GetSpellName(spellID)
        if name and not Secret(name) and name == lastAttempt.name and GetTime() - lastAttempt.time < 2 then
            lastAttempt = nil
            if event == "UNIT_SPELLCAST_SUCCEEDED" then ns.Effects.Play() end
            if ns.db.debug then
                Print(event == "UNIT_SPELLCAST_SUCCEEDED" and ("Placed: " .. name) or ("Failed: " .. name))
            end
        end
    end
end)

-- Slash commands (see MSG_HELP) ---------------------------------------------------
SLASH_TOTEMRUF1 = "/totemruf"
--- Handles "/totemruf <command> [argument]" (commands: see MSG_HELP).
---@param msg string
SlashCmdList.TOTEMRUF = function(msg)
    if ns.inactive then
        Print(ns.L.MSG_NOT_SHAMAN)
        return
    end
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    local arg = (msg or ""):lower():match("^%s*%S+%s+(%S+)")
    if cmd == "scan" then
        local byElement, unmatched = RebuildTotems()
        for _, element in ipairs(ns.Elements.list) do
            local parts = {}
            for _, t in ipairs(byElement[element.key]) do
                parts[#parts + 1] = (t.status == "ready" and "|cff40ff40" or "|cff808080") .. t.name .. "|r"
            end
            Print(("%s: %s"):format(ns.L[element.labelKey], table.concat(parts, ", ")))
        end
        local util = {}
        for _, t in ipairs(ns.utility or {}) do
            util[#util + 1] = (t.status == "ready" and "|cff40ff40" or "|cff808080") .. t.name .. "|r"
        end
        Print(ns.L.MSG_SCAN_UTILITY .. " " .. table.concat(util, ", "))
        if #unmatched > 0 then
            Print("|cffff6060" .. ns.L.MSG_SCAN_UNMATCHED .. "|r " .. table.concat(unmatched, ", "))
        end
        for _, t in ipairs(ns.SpellBook.ScanTotems()) do
            local ranks = {}
            for _, r in ipairs(t.ranks) do
                ranks[#ranks + 1] = ("%s=%s"):format((r.rank and r.rank ~= "") and r.rank or "-", tostring(r.spellID))
            end
            print(("  %s  [%s]"):format(t.name, table.concat(ranks, ", ")))
        end
    elseif cmd == "preview" then
        if ns.Ring.IsPreview() and not arg then
            ns.Ring.SetPreview(nil)
        elseif arg and PREVIEW_ELEMENTS[arg] then
            ns.Ring.SetPreview("totem", PREVIEW_ELEMENTS[arg])
        elseif not ns.Ring.SetPreview("element") then
            Print(ns.L.MSG_PREVIEW_BUSY)
        end
    elseif cmd == "theme" then
        if arg and ns.Themes.Exists(arg) then
            ns.db.theme = arg
            if not ns.ApplyTheme() then Print(ns.L.MSG_AFTER_COMBAT_CHANGE) end
            Print(ns.L.MSG_THEME:format(ns.L[ns.Themes.Get(arg).labelKey]))
        else
            local keys = {}
            for _, t in ipairs(ns.Themes.List()) do keys[#keys + 1] = t.key end
            Print(ns.L.MSG_THEME_LIST:format(ns.db.theme, table.concat(keys, ", ")))
        end
    elseif cmd == "sprache" or cmd == "language" then
        local codes = { de = "deDE", en = "enUS", auto = "auto" }
        if arg and codes[arg] then
            ns.db.language = codes[arg]
            ns.SetLanguage(ns.db.language)
            ns.Ring.UpdateBindingNames()
            ns.Ring.Refresh()
            Print(ns.L.MSG_LANGUAGE_SET:format(arg))
        else
            Print(ns.L.MSG_LANGUAGE:format(ns.db.language))
        end
    elseif cmd == "info" then
        ns.PrintInfo()
    elseif cmd == "" or cmd == "options" or cmd == "optionen" then
        ns.Options.Toggle()
    elseif cmd == "totembar" then
        -- Diagnostics for the Blizzard totem bar (Call of the Elements override).
        Print(("SetMultiCastSpell %s, GetMultiCastTotemSpells %s, MultiCastActionBarFrame %s"):format(
            type(SetMultiCastSpell), type(GetMultiCastTotemSpells), tostring(MultiCastActionBarFrame ~= nil)))
        for i = 1, 12 do
            local b = _G["MultiCastActionButton" .. i]
            if b then
                local action = b.action or (b.GetAttribute and b:GetAttribute("action"))
                local kind, id = action and GetActionInfo(action)
                print(("  MultiCastActionButton%d: action %s, %s %s, %s"):format(i, tostring(action), tostring(kind), tostring(id),
                    tostring(id and ns.SpellBook.GetSpellName(id))))
            end
        end
        for _, b in ipairs({ "MultiCastSummonSpellButton", "MultiCastRecallSpellButton" }) do
            local f = _G[b]
            if f then print(("  %s: spell %s"):format(b, tostring(f.spellID or (f.GetAttribute and f:GetAttribute("spell"))))) end
        end
        if GetMultiCastTotemSpells then
            for slot = 1, 4 do
                local spells = { GetMultiCastTotemSpells(slot) }
                print(("  GetMultiCastTotemSpells(%d): %d spells, first %s"):format(slot, #spells, tostring(spells[1])))
            end
        end
    elseif cmd == "set" then
        local wanted = (msg or ""):match("^%s*%S+%s+(.+)$")
        local index = tonumber(wanted)
        if not index and wanted then
            for i, set in ipairs(ns.charDB.sets) do
                if set.name:lower() == wanted:lower() then index = i end
            end
        end
        if index and ns.charDB.sets[index] then
            ns.SetActiveSet(index)
        else
            Print(ns.L.MSG_ACTIVE_NONE:format(ns.ActiveSetName() or "-"))
        end
    elseif cmd == "debug" then
        ns.db.debug = not ns.db.debug
        Print(ns.L.MSG_DEBUG:format(ns.db.debug and ns.L.MSG_ON or ns.L.MSG_OFF))
    elseif cmd == "close" then
        if not ns.Ring.Close() then Print(ns.L.MSG_CLOSE_COMBAT) end
    else
        Print(ns.L.MSG_HELP)
    end
end
