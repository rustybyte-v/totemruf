-- tests/test_codec.lua
-- Unit tests for Core/Codec.lua: serializer round trips, hostile input, Base64.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local Codec = ns.Codec
local tests = {}

function tests.roundtrip()
    local data = { name = "Dungeon", n = 3.5, flag = true, off = false, list = { "a", "b:c", { x = 1 } }, [2] = "two" }
    local text = Codec.Serialize(data)
    local back = assert(Codec.Deserialize(text))
    T.eq(back.name, "Dungeon"); T.eq(back.n, 3.5); T.eq(back.flag, true); T.eq(back.off, false)
    T.eq(back.list[2], "b:c"); T.eq(back.list[3].x, 1); T.eq(back[2], "two")
    T.eq(Codec.Serialize(back), text, "stable text")
end

function tests.strings_with_special_characters()
    local s = "Totem der Steinhaut – Rang 2 {}:;s5"
    T.eq(Codec.Deserialize(Codec.Serialize(s)), s)
end

function tests.rejects_garbage_without_executing_anything()
    T.eq((Codec.Deserialize("os.exit()")), nil)
    T.eq((Codec.Deserialize("{s1:a")), nil, "unterminated")
    T.eq((Codec.Deserialize("s99:abc")), nil, "bad length")
    T.eq((Codec.Deserialize("{TT}")), nil, "boolean key")
    T.eq((Codec.Deserialize("n1;n2;")), nil, "trailing data")
    T.eq((Codec.Deserialize("")), nil)
    local deep = string.rep("{s1:a", 20) .. "T" .. string.rep("}", 20)
    T.eq((Codec.Deserialize(deep)), nil, "too deep")
end

function tests.base64_roundtrip()
    for _, s in ipairs({ "", "a", "ab", "abc", "abcd", "Totemruf ÄÖÜ ß\n\0\255" }) do
        T.eq(Codec.DecodeBase64(Codec.EncodeBase64(s)), s, ("%q"):format(s))
    end
    T.eq(Codec.EncodeBase64("Man"), "TWFu")
    T.eq(Codec.EncodeBase64("Ma"), "TWE=")
    T.eq(Codec.DecodeBase64("TW E=\n"), "Ma", "whitespace ignored")
    T.eq(Codec.DecodeBase64("TWE"), nil, "bad length")
    T.eq(Codec.DecodeBase64("T=Fu"), nil, "padding in the middle")
end

return tests
