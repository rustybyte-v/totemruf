-- tests/test_catalog.lua
-- Unit tests for Core/Catalog.lua: catalog entries, building the ring content, rank fans, utility spells.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local C = ns.Catalog
local tests = {}

local NAMES = { [8071] = "Stoneskin Totem", [3599] = "Searing Totem", [5394] = "Healing Stream Totem", [8512] = "Windfury Totem",
    [437009] = "Totemic Call", [36936] = "Totemic Recall" }
local function Name(id) return NAMES[id] end
local function Icon(id) return "icon" .. id end

function tests.every_entry_has_element_and_unique_key()
    local seen = {}
    for _, element in ipairs(ns.Elements.list) do
        local list = C.ForElement(element.key)
        T.ok(#list > 0, element.key .. " has totems")
        T.ok(#list <= ns.SecureSnippets.MAX_SEGMENTS, element.key .. " fits the ring")
        for _, e in ipairs(list) do
            T.ok(not seen[e.key], "unique " .. e.key)
            seen[e.key] = true
            T.eq(C.GetTotem(e.key).element, element.key)
            T.eq(C.BySpellID(e.spellID).key, e.key)
        end
    end
end

function tests.fire_totems_never_in_earth()
    for _, e in ipairs(C.ForElement("earth")) do
        T.ok(e.key ~= "searing" and e.key ~= "magma" and e.key ~= "fire_nova", e.key)
    end
    T.eq(C.GetTotem("searing").element, "fire")
end

function tests.build_marks_learned_and_locked_and_skips_unknown_spells()
    local learned = { ["Searing Totem"] = { icon = 111 }, ["Mystery Totem"] = { icon = 5 } }
    local byElement, unmatched = C.Build(Name, Icon, learned)
    T.eq(#byElement.fire, 1, "only resolvable spells")
    T.eq(byElement.fire[1].key, "searing"); T.eq(byElement.fire[1].status, "ready"); T.eq(byElement.fire[1].icon, 111)
    T.eq(byElement.earth[1].key, "stoneskin"); T.eq(byElement.earth[1].status, "locked"); T.eq(byElement.earth[1].icon, "icon8071")
    T.eq(#unmatched, 1); T.eq(unmatched[1], "Mystery Totem")
end

function tests.utility_spells_are_matched_not_reported()
    local learned = { ["Totemic Call"] = { icon = 1 }, ["Totemic Recall"] = { icon = 2 } }
    local _, unmatched, utility = C.Build(Name, Icon, learned)
    T.eq(#unmatched, 0, "Totemic Call/Recall are known")
    T.eq(#utility, 2, "Call of the Elements skipped: client does not know it")
    T.eq(utility[1].key, "totemic_call"); T.eq(utility[1].status, "ready")
end

function tests.lower_ranks_for_the_fan()
    local learned = { ["Stoneskin Totem"] = { icon = 1, ranks = {
        { rank = "Rank 1", spellID = 8071 }, { rank = "Rank 2", spellID = 8154 }, { rank = "Rank 3", spellID = 8155 } } } }
    local byElement = C.Build(Name, Icon, learned)
    local stoneskin = byElement.earth[1]
    T.eq(stoneskin.rankLabel, "3")
    T.eq(#stoneskin.ranks, 2)
    T.eq(stoneskin.ranks[1].spell, "Stoneskin Totem(Rank 2)"); T.eq(stoneskin.ranks[1].label, "2")
    T.eq(stoneskin.ranks[2].spell, "Stoneskin Totem(Rank 1)")
    T.eq(#C.LowerRanks("X", { { rank = "", spellID = 1 } }), 0, "spells without ranks have no fan")
end

return tests
