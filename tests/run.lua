-- Test runner for the pure modules. Usage (from the repository root):
--   lua tests/run.lua
-- Loads every file listed in Totemruf.toc except Client\ (game binding),
-- passing ("Totemruf", ns) like the game client does.

local ROOT = "Totemruf/"

local function LoadAddon()
    local ns = {}
    local toc = assert(io.open(ROOT .. "Totemruf.toc", "r"))
    for line in toc:lines() do
        line = line:gsub("\r", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if line ~= "" and not line:match("^#") and not line:match("^Client\\") then
            local path = ROOT .. line:gsub("\\", "/")
            local chunk = assert(loadfile(path))
            chunk("Totemruf", ns)
        end
    end
    toc:close()
    -- reference model of the select gesture (not shipped with the addon)
    assert(loadfile("tests/support/SelectionModel.lua"))("Totemruf", ns)
    return ns
end

local results = { passed = 0, failed = 0 }

local T = {}

function T.eq(actual, expected, message)
    if actual ~= expected then
        error((message or "values differ") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

function T.near(actual, expected, message, tolerance)
    if math.abs(actual - expected) > (tolerance or 1e-6) then
        error((message or "values differ") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

function T.ok(value, message)
    if not value then error(message or "expected truthy value", 2) end
end

function T.errors(fn, message)
    if pcall(fn) then error(message or "expected an error", 2) end
end

local function RunSuite(name)
    local ns = LoadAddon()
    local suite = assert(loadfile("tests/" .. name .. ".lua"))(ns, T)
    local names = {}
    for testName in pairs(suite) do names[#names + 1] = testName end
    table.sort(names)
    for _, testName in ipairs(names) do
        local ok, err = pcall(suite[testName])
        if ok then
            results.passed = results.passed + 1
        else
            results.failed = results.failed + 1
            print("FAIL " .. name .. " :: " .. testName .. "\n     " .. tostring(err))
        end
    end
end

for _, name in ipairs({ "test_geometry", "test_selection", "test_settings", "test_themes", "test_secure", "test_catalog", "test_timers", "test_sets", "test_keys", "test_codec", "test_profiles", "test_range", "test_combat", "test_looks" }) do
    RunSuite(name)
end

print(("%d passed, %d failed"):format(results.passed, results.failed))
if results.failed > 0 then os.exit(1) end
