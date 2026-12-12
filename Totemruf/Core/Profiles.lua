-- Core/Profiles.lua
-- Profiles: named bundles of sets and settings, shared by characters, plus
-- export/import as text. Pure logic.
--
-- In a profile: design, display mode, behavior options, utility spells,
-- sets. Not in a profile (per computer): size, position, bar layout, minimap
-- icon, language, window size/font - and key bindings, which WoW keeps
-- itself. Stored in TotemrufDB.profiles; TotemrufCharDB.profile names the
-- profile of a character.
local _, ns = ...

local Profiles = {}
ns.Profiles = Profiles

Profiles.DEFAULT_NAME = "Standard"
--- Most profiles (fits the list on the options page).
Profiles.MAX = 6 -- fits the list on the options page
Profiles.MAX_NAME = 24
Profiles.EXPORT_PREFIX = "TOTEMRUF1:"

--- Default values of every profile field.
Profiles.DEFAULTS = {
    theme = "runes",
    displayMode = "classic",
    alwaysShow = true, -- ring always visible (default: visible right after installing)
    ringHover = false, -- with alwaysShow: the resting ring is invisible until the mouse is over it
    barAlwaysShow = true, -- bar always visible
    barHover = false, -- with barAlwaysShow: invisible until the mouse is over it
    afterCast = "return",
    showRanks = false,
    showTimers = true,
    callEffect = true,
    showTooltips = true,
    barSetNames = true,
    barLogo = true, -- Totemruf logo at the start of the bar (collapses / expands it)
    rowVisibility = "close", -- totem row of the bar after placing: "close" | "fade" | "keep"
    sequenceReset = 10,
    hideBlizzardTotemBar = false,
    utility = {
        totemic_call = { show = true, bar = true, angle = 225 },
        totemic_recall = { show = true, bar = true, angle = 135 },
        call_of_the_elements = { show = true, bar = true, angle = 315 },
    },
    sets = {},
    activeSet = 0,
    autoSwitch = true,
}

--- Keys that live in the profile (everything else stays account or
--- character wide).
Profiles.KEYS = {}
for key in pairs(Profiles.DEFAULTS) do Profiles.KEYS[key] = true end

--- Recommended sets of the standard profile (catalog keys; unlearned
--- totems show as locked until learned).
Profiles.RECOMMENDED_SETS = {
    { name = "Solo", behavior = "ring", auto = { world = true },
      totems = { "stoneskin", "healing_stream", "searing" } },
    { name = "Dungeon", behavior = "sequence", auto = { dungeon = true },
      totems = { "strength_of_earth", "mana_spring", "windfury", "searing" } },
    { name = "Raid", behavior = "sequence", auto = { raid = true },
      totems = { "strength_of_earth", "mana_spring", "windfury", "grace_of_air", "flametongue" } },
    { name = "PvP", behavior = "ring", auto = { pvp = true },
      totems = { "tremor", "grounding", "poison_cleansing", "searing" } },
}

--- Deep copy of a value (tables recursively).
local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = Copy(v) end
    return result
end
Profiles.Copy = Copy

-- Repairs a profile: missing/invalid fields, sets, active set.
Profiles.ROW_VISIBILITY = { close = true, fade = true, keep = true }

--- Repairs a profile: fills defaults, removes unknown fields, clamps values
--- and repairs sets and the active set.
---@param profile any
---@param catalog table Core/Catalog.lua
---@param themes? table Themes/Themes.lua
---@return table profile
function Profiles.Normalize(profile, catalog, themes)
    profile = type(profile) == "table" and profile or {}
    -- before its own option the bar followed the ring's "always show"
    if profile.barAlwaysShow == nil and profile.alwaysShow ~= nil then profile.barAlwaysShow = profile.alwaysShow and true or false end
    profile = ns.Settings.ApplyDefaults(profile, Profiles.DEFAULTS)
    if not Profiles.ROW_VISIBILITY[profile.rowVisibility] then profile.rowVisibility = "close" end
    for key in pairs(profile) do
        if not Profiles.KEYS[key] then profile[key] = nil end
    end
    if themes and not themes.Exists(profile.theme) then
        profile.theme = ns.Settings.RENAMED_THEMES[profile.theme] or ns.Settings.DEFAULT_THEME
    end
    if profile.displayMode ~= "sets" then profile.displayMode = "classic" end
    if profile.afterCast ~= "stay" then profile.afterCast = "return" end
    profile.sequenceReset = ns.Sets.ClampReset(profile.sequenceReset)
    for key, u in pairs(profile.utility) do
        if type(u) == "table" then u.angle = ns.Settings.ClampAngle(u.angle) else profile.utility[key] = nil end
    end
    profile.sets = ns.Sets.Normalize(profile.sets, catalog)
    profile.activeSet = ns.Sets.ValidActive(profile.sets, profile.activeSet) or 0
    return profile
end

--- The standard profile: defaults (or the given options) plus the
--- recommended sets.
---@param catalog table Core/Catalog.lua
---@param options? table profile whose options are kept
---@return table profile
function Profiles.Recommended(catalog, options)
    local profile = Copy(options or Profiles.DEFAULTS)
    profile.sets = {}
    for i, spec in ipairs(Profiles.RECOMMENDED_SETS) do
        local set = ns.Sets.New(spec.name)
        set.behavior = spec.behavior
        for situation in pairs(spec.auto) do set.auto[situation] = true end
        for _, key in ipairs(spec.totems) do ns.Sets.AddTotem(set, key, nil, catalog) end
        profile.sets[i] = set
    end
    profile.activeSet = 1
    return profile
end

--- Profile fields of the saved variables from before profiles existed.
---@param account table TotemrufDB
---@param character table TotemrufCharDB
---@return table profile (not normalized)
function Profiles.FromLegacy(account, character)
    local profile = {}
    for key in pairs(Profiles.KEYS) do
        local source = (key == "sets" or key == "displayMode" or key == "activeSet" or key == "autoSwitch") and character or account
        if type(source) == "table" and source[key] ~= nil then profile[key] = Copy(source[key]) end
    end
    return profile
end

--- True when a character still has sets from before profiles existed.
local function HasLegacySets(character)
    return type(character) == "table" and type(character.sets) == "table" and #character.sets > 0
end

--- Sets up the profiles on load: creates the standard profile, turns old
--- character sets into a profile, follows renames and repairs every profile.
---@param account table TotemrufDB
---@param character table TotemrufCharDB
---@param catalog table Core/Catalog.lua
---@param themes table Themes/Themes.lua
---@param characterName string|nil name of a profile made from this character's old sets
---@return table profile the profile of this character
function Profiles.Setup(account, character, catalog, themes, characterName)
    if type(account.profiles) ~= "table" then account.profiles = {} end
    local profiles = account.profiles
    if not profiles[Profiles.DEFAULT_NAME] then
        -- keep the options the player already chose; add the recommended sets
        local options = Profiles.Normalize(Profiles.FromLegacy(account, {}), catalog, themes)
        profiles[Profiles.DEFAULT_NAME] = Profiles.Recommended(catalog, options)
    end
    if not character.profile then
        if HasLegacySets(character) then
            -- this character's own sets become its profile
            local name = Profiles.UniqueName(profiles, characterName or "Profil")
            profiles[name] = Profiles.FromLegacy(account, character)
            character.profile = name
        else
            character.profile = Profiles.DEFAULT_NAME
        end
    end
    character.profile = Profiles.Resolve(account, character.profile)
    for name, profile in pairs(profiles) do
        profiles[name] = Profiles.Normalize(profile, catalog, themes)
    end
    if not profiles[character.profile] then character.profile = Profiles.DEFAULT_NAME end
    return profiles[character.profile]
end

--- Follows renames (other characters may still point at the old name).
---@param account table TotemrufDB
---@param name string|nil
---@return string|nil name
function Profiles.Resolve(account, name)
    local renames = type(account.profileRenames) == "table" and account.profileRenames or {}
    local guard = 0
    while name and renames[name] and not (account.profiles and account.profiles[name]) and guard < 20 do
        name = renames[name]
        guard = guard + 1
    end
    return name
end

--- Renames a profile and remembers the rename for other characters.
---@param account table TotemrufDB
---@param old string
---@param new string
---@return string|nil name the new name
---@return string|nil reason "name" | "standard" | "missing" | "exists"
function Profiles.Rename(account, old, new)
    new = Profiles.CleanName(new)
    if not new then return nil, "name" end
    if old == Profiles.DEFAULT_NAME then return nil, "standard" end
    if not account.profiles[old] then return nil, "missing" end
    if new == old then return new end
    if account.profiles[new] then return nil, "exists" end
    account.profiles[new], account.profiles[old] = account.profiles[old], nil
    account.profileRenames = type(account.profileRenames) == "table" and account.profileRenames or {}
    account.profileRenames[old] = new
    account.profileRenames[new] = nil
    return new
end

--- Profile name without control characters and escape codes, trimmed and
--- shortened to MAX_NAME characters.
---@param name any
---@return string|nil name nil when nothing is left
function Profiles.CleanName(name)
    if type(name) ~= "string" then return nil end
    name = name:gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return nil end
    return name:sub(1, Profiles.MAX_NAME)
end

--- "Name", "Name 2", "Name 3" ... whichever is free.
---@param profiles table<string, table>
---@param base string|nil
---@return string
function Profiles.UniqueName(profiles, base)
    base = Profiles.CleanName(base) or "Profil"
    if not profiles[base] then return base end
    local i = 2
    while profiles[base .. " " .. i] do i = i + 1 end
    return base .. " " .. i
end

--- Number of profiles.
---@param profiles table<string, table>
---@return integer
function Profiles.Count(profiles)
    local n = 0
    for _ in pairs(profiles) do n = n + 1 end
    return n
end

--- Profile names sorted alphabetically, the standard profile first.
---@param profiles table<string, table>
---@return string[]
function Profiles.Names(profiles)
    local names = {}
    for name in pairs(profiles) do
        if name ~= Profiles.DEFAULT_NAME then names[#names + 1] = name end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    if profiles[Profiles.DEFAULT_NAME] then table.insert(names, 1, Profiles.DEFAULT_NAME) end
    return names
end

--- Export text of a profile (profile fields only): "TOTEMRUF1:<base64>".
---@param profile table
---@param name string suggested name for the importer
---@return string
function Profiles.Export(profile, name)
    local data = { name = name, profile = {} }
    for key in pairs(Profiles.KEYS) do data.profile[key] = Copy(profile[key]) end
    return Profiles.EXPORT_PREFIX .. ns.Codec.EncodeBase64(ns.Codec.Serialize(data))
end

--- Reads an export text. The content is only parsed as data and then
--- normalized like a saved profile.
---@param text any
---@param catalog table Core/Catalog.lua
---@param themes table Themes/Themes.lua
---@return table|nil profile
---@return string|nil nameOrReason suggested name, or the reason: "empty" | "prefix" | "format"
function Profiles.Import(text, catalog, themes)
    if type(text) ~= "string" then return nil, "empty" end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil, "empty" end
    if text:sub(1, #Profiles.EXPORT_PREFIX) ~= Profiles.EXPORT_PREFIX then return nil, "prefix" end
    local raw = ns.Codec.DecodeBase64(text:sub(#Profiles.EXPORT_PREFIX + 1))
    if not raw then return nil, "format" end
    local data = ns.Codec.Deserialize(raw)
    if type(data) ~= "table" or type(data.profile) ~= "table" then return nil, "format" end
    return Profiles.Normalize(data.profile, catalog, themes), Profiles.CleanName(data.name)
end
