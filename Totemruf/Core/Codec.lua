-- Core/Codec.lua
-- Text form of shared data (profile export/import): a small serializer for
-- nil/boolean/number/string/table plus Base64. Pure Lua 5.1, no bit library.
--
-- Security: reading NEVER executes code. The text is parsed as data, with
-- limits for length, nesting depth and number of entries, so a hostile import
-- text can neither run code nor exhaust memory.
local _, ns = ...

local Codec = {}
ns.Codec = Codec

Codec.MAX_TEXT = 60000
Codec.MAX_DEPTH = 8
Codec.MAX_ENTRIES = 4000

-- Serializer ------------------------------------------------------------------
-- s<len>:<bytes>  string     n<number>;  number     T / F  boolean
-- {<key><value>...}  table   (keys: strings or numbers)

--- Appends the serialized form of `value` to `out`. Functions, userdata and
--- keys other than strings/numbers are skipped; table keys are sorted so the
--- same data always gives the same text.
---@param value any
---@param out string[]
---@param depth integer
local function Write(value, out, depth)
    local t = type(value)
    if t == "string" then
        out[#out + 1] = "s" .. #value .. ":" .. value
    elseif t == "number" then
        if value ~= value or value == math.huge or value == -math.huge then value = 0 end
        out[#out + 1] = "n" .. string.format("%.14g", value) .. ";"
    elseif t == "boolean" then
        out[#out + 1] = value and "T" or "F"
    elseif t == "table" then
        if depth > Codec.MAX_DEPTH then error("too deep") end
        out[#out + 1] = "{"
        local keys = {}
        for k in pairs(value) do
            local kt = type(k)
            if kt == "string" or kt == "number" then keys[#keys + 1] = k end
        end
        -- stable order: same data gives the same text
        table.sort(keys, function(a, b)
            if type(a) == type(b) then return a < b end
            return type(a) == "number"
        end)
        for _, k in ipairs(keys) do
            local v = value[k]
            local vt = type(v)
            if vt == "string" or vt == "number" or vt == "boolean" or vt == "table" then
                Write(k, out, depth + 1)
                Write(v, out, depth + 1)
            end
        end
        out[#out + 1] = "}"
    end
end

--- Serializes a value into the compact text format.
---@param value any
---@return string
function Codec.Serialize(value)
    local out = {}
    Write(value, out, 0)
    return table.concat(out)
end

--- Reads one value starting at position `i`; raises an error on bad input.
---@param text string
---@param i integer
---@param depth integer
---@param budget { n: integer } table entries read so far
---@return any value
---@return integer next position after the value
local function Read(text, i, depth, budget)
    local c = text:sub(i, i)
    if c == "s" then
        local colon = text:find(":", i + 1, true)
        if not colon then error("bad string") end
        local len = tonumber(text:sub(i + 1, colon - 1))
        if not len or len < 0 or colon + len > #text then error("bad string length") end
        return text:sub(colon + 1, colon + len), colon + len + 1
    elseif c == "n" then
        local semi = text:find(";", i + 1, true)
        if not semi then error("bad number") end
        local n = tonumber(text:sub(i + 1, semi - 1))
        if not n then error("bad number") end
        return n, semi + 1
    elseif c == "T" then
        return true, i + 1
    elseif c == "F" then
        return false, i + 1
    elseif c == "{" then
        if depth > Codec.MAX_DEPTH then error("too deep") end
        local t = {}
        i = i + 1
        while text:sub(i, i) ~= "}" do
            if i > #text then error("unterminated table") end
            budget.n = budget.n + 1
            if budget.n > Codec.MAX_ENTRIES then error("too many entries") end
            local k, v
            k, i = Read(text, i, depth + 1, budget)
            if type(k) ~= "string" and type(k) ~= "number" then error("bad key") end
            v, i = Read(text, i, depth + 1, budget)
            t[k] = v
        end
        return t, i + 1
    end
    error("unexpected character")
end

--- Parses a serialized text back into a value (data only).
---@param text string
---@return any|nil value
---@return string|nil err reason when the text is rejected
function Codec.Deserialize(text)
    if type(text) ~= "string" or #text == 0 or #text > Codec.MAX_TEXT then return nil, "size" end
    local ok, value, nextPos = pcall(Read, text, 1, 0, { n = 0 })
    if not ok then return nil, value end
    if nextPos ~= #text + 1 then return nil, "trailing data" end
    return value
end

-- Base64 ----------------------------------------------------------------------

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DECODE = {}
for i = 1, #ALPHABET do DECODE[ALPHABET:sub(i, i)] = i - 1 end

--- Base64 encoding (standard alphabet, with padding).
---@param data string
---@return string
function Codec.EncodeBase64(data)
    local out = {}
    for i = 1, #data, 3 do
        local a, b, c = data:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local c1 = math.floor(n / 262144) % 64
        local c2 = math.floor(n / 4096) % 64
        local c3 = math.floor(n / 64) % 64
        local c4 = n % 64
        out[#out + 1] = ALPHABET:sub(c1 + 1, c1 + 1) .. ALPHABET:sub(c2 + 1, c2 + 1)
            .. (b and ALPHABET:sub(c3 + 1, c3 + 1) or "=") .. (c and ALPHABET:sub(c4 + 1, c4 + 1) or "=")
    end
    return table.concat(out)
end

--- Base64 decoding; whitespace and line breaks are ignored.
---@param text string
---@return string|nil data nil when the text is not valid Base64
function Codec.DecodeBase64(text)
    text = text:gsub("[^%w%+/=]", "")
    if #text % 4 ~= 0 then return nil end
    local out = {}
    for i = 1, #text, 4 do
        local chunk = text:sub(i, i + 3)
        local n, pad = 0, 0
        for j = 1, 4 do
            local ch = chunk:sub(j, j)
            local v
            if ch == "=" then
                v, pad = 0, pad + 1
            else
                v = DECODE[ch]
                if not v or pad > 0 then return nil end
            end
            n = n * 64 + v
        end
        local b1 = math.floor(n / 65536) % 256
        local b2 = math.floor(n / 256) % 256
        local b3 = n % 256
        out[#out + 1] = string.char(b1)
        if pad < 2 then out[#out + 1] = string.char(b2) end
        if pad < 1 then out[#out + 1] = string.char(b3) end
    end
    return table.concat(out)
end
