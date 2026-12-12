-- tests/test_profiles.lua
-- Unit tests for Core/Profiles.lua: standard profile, migration, renames, export/import.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local P = ns.Profiles
local C = ns.Catalog
local tests = {}

function tests.standard_profile_has_the_recommended_sets()
    local p = P.Recommended(C)
    T.eq(#p.sets, 4)
    T.eq(p.sets[1].name, "Solo"); T.eq(p.sets[2].name, "Dungeon"); T.eq(p.sets[3].name, "Raid"); T.eq(p.sets[4].name, "PvP")
    T.eq(p.sets[2].behavior, "sequence")
    T.ok(p.sets[3].auto.raid and p.sets[4].auto.pvp)
    T.eq(p.sets[4].list[1].key, "tremor")
    T.eq(#p.sets[3].list, 5)
    T.ok(p.sets[3].list[3].call and not p.sets[3].list[4].call, "raid: one air totem ticked for Call of the Elements")
    T.eq(p.activeSet, 1)
    -- every recommended totem exists in the catalog
    for _, spec in ipairs(P.RECOMMENDED_SETS) do
        for _, key in ipairs(spec.totems) do T.ok(C.GetTotem(key), key) end
    end
end

function tests.first_start_keeps_old_sets_and_options()
    local account = { theme = "bar", alwaysShow = true, scale = 1.2, utility = { totemic_call = { angle = 90 } } }
    local character = { sets = { { name = "Mine", list = { { key = "tremor" } } } }, displayMode = "sets", activeSet = 1 }
    local profile = P.Setup(account, character, C, ns.Themes, "Rusty")
    T.eq(character.profile, "Rusty", "old sets become the character's profile")
    T.eq(profile.sets[1].name, "Mine"); T.eq(profile.displayMode, "sets"); T.eq(profile.theme, "bar")
    T.eq(profile.alwaysShow, true); T.eq(profile.utility.totemic_call.angle, 90)
    T.eq(profile.scale, nil, "size is not part of a profile")
    local standard = account.profiles[P.DEFAULT_NAME]
    T.eq(#standard.sets, 4, "standard profile added")
    T.eq(standard.theme, "bar", "standard keeps the chosen options")
    -- a second character without old sets uses the standard profile
    local other = {}
    T.eq(P.Setup(account, other, C, ns.Themes, "Other"), standard)
    T.eq(other.profile, P.DEFAULT_NAME)
end

function tests.missing_profile_falls_back_to_standard()
    local account = {}
    local character = { profile = "gone" }
    P.Setup(account, character, C, ns.Themes, "X")
    T.eq(character.profile, P.DEFAULT_NAME)
end

function tests.normalize_repairs_and_strips()
    local p = P.Normalize({ theme = "nope", displayMode = "x", sequenceReset = 999, foo = 1,
        sets = { { name = "A", list = { { key = "searing" } } } }, activeSet = 5 }, C, ns.Themes)
    T.eq(p.theme, "runes"); T.eq(p.displayMode, "classic"); T.eq(p.sequenceReset, 60)
    T.eq(p.foo, nil, "unknown keys removed")
    T.eq(p.activeSet, 0, "invalid active set")
    T.eq(p.utility.totemic_recall.angle, 135, "defaults filled")
end

function tests.names()
    local profiles = { Standard = {}, b = {}, A = {} }
    local names = P.Names(profiles)
    T.eq(names[1], "Standard"); T.eq(names[2], "A"); T.eq(names[3], "b")
    T.eq(P.UniqueName(profiles, "A"), "A 2")
    T.eq(P.UniqueName(profiles, "  New|cff  "), "Newcff")
    T.eq(P.CleanName("   "), nil)
    T.eq(#P.CleanName(string.rep("x", 40)), P.MAX_NAME)
end

function tests.export_import_roundtrip()
    local p = P.Recommended(C)
    p.theme = "bar"
    local text = P.Export(p, "Gilde")
    T.ok(text:sub(1, #P.EXPORT_PREFIX) == P.EXPORT_PREFIX)
    local back, name = P.Import("  " .. text .. "\n", C, ns.Themes)
    T.ok(back, "imported")
    T.eq(name, "Gilde"); T.eq(back.theme, "bar"); T.eq(#back.sets, 4); T.eq(back.sets[2].list[1].key, "strength_of_earth")
end

function tests.import_rejects_bad_text()
    T.eq(select(2, P.Import("hello", C, ns.Themes)), "prefix")
    T.eq(select(2, P.Import(P.EXPORT_PREFIX .. "!!!!", C, ns.Themes)), "format")
    T.eq(select(2, P.Import(P.EXPORT_PREFIX .. ns.Codec.EncodeBase64("n1;"), C, ns.Themes)), "format")
    T.eq(select(2, P.Import("", C, ns.Themes)), "empty")
    -- hostile content is only data and gets cleaned
    local evil = P.EXPORT_PREFIX .. ns.Codec.EncodeBase64(ns.Codec.Serialize({ profile = {
        theme = "os.execute('x')", sets = { { name = string.rep("A", 200), list = { { key = "nope" } }, behavior = "run" } },
        extra = { deep = true } } }))
    local p = P.Import(evil, C, ns.Themes)
    T.eq(p.theme, "runes"); T.eq(p.extra, nil); T.eq(#p.sets[1].list, 0); T.eq(p.sets[1].behavior, "ring")
end

function tests.rename_follows_for_other_characters()
    local account = {}
    local me = {}
    P.Setup(account, me, C, ns.Themes, "Me")
    account.profiles.Raid = P.Recommended(C)
    local other = { profile = "Raid" }
    T.eq(P.Rename(account, "Raid", "Schlachtzug"), "Schlachtzug")
    T.eq(account.profiles.Raid, nil)
    P.Setup(account, other, C, ns.Themes, "Other")
    T.eq(other.profile, "Schlachtzug", "logs in later and follows the rename")
    T.eq(select(2, P.Rename(account, P.DEFAULT_NAME, "X")), "standard", "standard stays")
    T.eq(select(2, P.Rename(account, "Schlachtzug", P.DEFAULT_NAME)), "exists")
    T.eq(select(2, P.Rename(account, "Schlachtzug", "  ")), "name")
end

function tests.bar_always_show_follows_the_old_setting()
    T.eq(P.Normalize({ alwaysShow = true }, C, ns.Themes).barAlwaysShow, true)
    T.eq(P.Normalize({ alwaysShow = false }, C, ns.Themes).barAlwaysShow, false)
    T.eq(P.Normalize({ alwaysShow = true, barAlwaysShow = false }, C, ns.Themes).barAlwaysShow, false, "own value wins")
    T.eq(P.Normalize({}, C, ns.Themes).barAlwaysShow, true, "fresh profiles show the bar")
    T.eq(P.Normalize({}, C, ns.Themes).alwaysShow, true, "fresh profiles show the ring")
end

function tests.row_visibility()
    T.eq(P.Normalize({}, C, ns.Themes).rowVisibility, "close")
    T.eq(P.Normalize({ rowVisibility = "fade" }, C, ns.Themes).rowVisibility, "fade")
    T.eq(P.Normalize({ rowVisibility = "x" }, C, ns.Themes).rowVisibility, "close")
    T.eq(P.Normalize({ barVisibility = "show" }, C, ns.Themes).barVisibility, nil, "old key removed")
end

return tests
