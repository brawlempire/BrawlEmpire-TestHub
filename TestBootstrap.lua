-- BRAWL EMPIRE | Test bootstrap (TEST branch only)
-- Loads the pinned testhub.lua and swaps ONE pin inside it in memory: the Universal module loader
-- commit. The Universal loader pins the RCU loader (Auto route button, Christmas Event eggs).
-- testhub.lua itself is not modified. If the pin is not found exactly once, the unpatched hub is
-- loaded instead (with a warning), so this can never make things worse than loading the hub directly.
-- Everything this file loads is pinned by commit SHA; only this small file is meant to be fetched by branch URL.
-- Retire this file once testhub.lua is re-pinned to the new Universal loader commit.
local HUB_COMMIT = "cc792db7d27578f121804ade36aeeb0eff637424"
local OLD_PIN = "8663bf4038b6ac964899709cad6be4ecc9b6bf3a"
local NEW_PIN = "4914fb5dd1fef339bef1b9c160e1013b8639be10"
local HUB_URL = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/" .. HUB_COMMIT .. "/testhub.lua"

local source = game:HttpGet(HUB_URL)
assert(type(source) == "string" and #source > 100000, "hub download failed")
source = source:gsub("\r\n", "\n")

local function count(text, needle)
    local n, from = 0, 1
    while true do
        local s, e = string.find(text, needle, from, true)
        if not s then return n end
        n, from = n + 1, e + 1
    end
end

if count(source, OLD_PIN) == 1 then
    local s, e = string.find(source, OLD_PIN, 1, true)
    source = string.sub(source, 1, s - 1) .. NEW_PIN .. string.sub(source, e + 1)
else
    warn("[Brawl Empire] Test bootstrap: Universal loader pin not found exactly once; loading the unpatched hub.")
end

local chunk, compileError = loadstring(source)
assert(chunk, compileError or "hub compilation failed")
return chunk(...)
