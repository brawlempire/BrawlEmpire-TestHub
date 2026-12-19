-- BRAWL EMPIRE | Untitled Boxing Game pinned entrypoint (TEST)
-- Universal.loader.lua is the only caller; this file is also safe to run directly.
local EXPECTED_GAME_ID = 4730278139
local EXPECTED_PLACE_ID = 13621938427
local MODULE_SHA = "d7df82446de4769272a81b5c4579a4bdd940248f"
local MODULE_PATH = "Modules/UntitledBoxing.module.lua"

if game.GameId ~= EXPECTED_GAME_ID and game.PlaceId ~= EXPECTED_PLACE_ID then
    return false, "Not running in Untitled Boxing Game"
end

local env = (getgenv and getgenv()) or _G
local Core = env.BrawlEmpire
if type(Core) ~= "table" or type(Core.API) ~= "number" or Core.API < 1
    or type(Core.Modules) ~= "table" or type(Core.Modules.register) ~= "function" then
    return false, "Core API 1 is unavailable"
end

local url = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/"
    .. MODULE_SHA .. "/" .. MODULE_PATH
local ok, result = pcall(function()
    local source = game:HttpGet(url)
    assert(type(source) == "string" and #source > 1000, "UBG module download failed or was incomplete")
    local chunk, compileError = loadstring(source)
    assert(type(chunk) == "function", compileError or "UBG module compilation failed")
    local loaded, reason = chunk()
    assert(loaded ~= false, reason or "UBG module registration failed")
    assert(type(Core.Modules.registry) == "table" and Core.Modules.registry["untitled-boxing-game"],
        "UBG module did not register its declared Id")
    return true
end)
if not ok then
    warn("[BrawlEmpire UBG Loader] " .. tostring(result))
    return false, tostring(result)
end
return true
