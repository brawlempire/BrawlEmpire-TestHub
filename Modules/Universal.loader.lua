-- BRAWL EMPIRE | Universal Module Loader (TEST)
-- API contract: Core API 1. This file only discovers/registers modules.
-- Core.Modules remains the authority for real GameId/PlaceId and tier checks.
-- Pin this loader by commit SHA from the hub bootstrap; never load it from a branch URL.

local env = (getgenv and getgenv()) or _G
local Core = env.BrawlEmpire
if type(Core) ~= "table" or type(Core.API) ~= "number" or type(Core.Modules) ~= "table" then
    warn("[Brawl Empire] Universal loader: Core API is unavailable.")
    return false, "Core API unavailable"
end

local MANIFEST = {
    Version = 1,
    CoreApi = 1,
    Modules = {
        {
            Id = "rebirth-champions-ultimate",
            Name = "Rebirth Champions: Ultimate",
            Api = 1,
            GameIds = { 7178032757 },
            PlaceIds = { 74260430392611 },
            Entry = "Modules/RCU.loader.lua",
            Commit = "68b937d11ed5cad335e2cd4fba557b8e09d69418",
        },
    },
}

local OWNER = "brawlempire"
local REPO = "BrawlEmpire-TestHub"
local function log(message)
    warn("[Brawl Empire] Universal loader: " .. tostring(message))
end

local function contains(list, value)
    if type(list) ~= "table" then return false end
    for _, item in pairs(list) do
        if item == value then return true end
    end
    return false
end

local function matches(entry)
    local gameMatch = type(entry.GameIds) ~= "table" or #entry.GameIds == 0
        or contains(entry.GameIds, game.GameId)
    local placeMatch = type(entry.PlaceIds) ~= "table" or #entry.PlaceIds == 0
        or contains(entry.PlaceIds, game.PlaceId)
    return gameMatch and placeMatch
end

local function validEntry(entry)
    if type(entry) ~= "table" then return false, "entry is not a table" end
    if type(entry.Id) ~= "string" or entry.Id == "" then return false, "missing Id" end
    if type(entry.Name) ~= "string" or entry.Name == "" then return false, "missing Name" end
    if type(entry.Api) ~= "number" then return false, "missing Api" end
    if type(entry.Entry) ~= "string" or not entry.Entry:match("^[%w%._/%-]+%.lua$") then
        return false, "invalid Entry path"
    end
    if type(entry.Commit) ~= "string" or not entry.Commit:match("^[%da-fA-F]+$") or #entry.Commit ~= 40 then
        return false, "Commit must be a 40-character SHA"
    end
    if type(entry.GameIds) ~= "table" and type(entry.PlaceIds) ~= "table" then
        return false, "GameIds or PlaceIds is required"
    end
    return true
end

if Core.API < MANIFEST.CoreApi then
    log("hub API is older than manifest requirement " .. tostring(MANIFEST.CoreApi))
    return false, "incompatible Core API"
end

local state = env.__BrawlEmpireUniversalLoader
if type(state) ~= "table" or state.core ~= Core or state.manifestVersion ~= MANIFEST.Version then
    state = { loaded = {}, manifestVersion = MANIFEST.Version, core = Core }
    env.__BrawlEmpireUniversalLoader = state
end

local registered, skipped, failed = 0, 0, 0
for _, entry in ipairs(MANIFEST.Modules) do
    local valid, why = validEntry(entry)
    if not valid then
        failed = failed + 1
        log("invalid manifest entry: " .. tostring(why))
    elseif entry.Api > Core.API then
        skipped = skipped + 1
        log(entry.Id .. " requires Core API " .. tostring(entry.Api))
    elseif not matches(entry) then
        skipped = skipped + 1
    elseif state.loaded[entry.Id] and type(Core.Modules.registry) == "table" and Core.Modules.registry[entry.Id] then
        registered = registered + 1
    else
        state.loaded[entry.Id] = nil
        local url = "https://raw.githubusercontent.com/" .. OWNER .. "/" .. REPO .. "/"
            .. entry.Commit .. "/" .. entry.Entry
        local ok, result = pcall(function()
            local source = game:HttpGet(url)
            assert(type(source) == "string" and #source > 100, "empty or invalid module response")
            local chunk, compileError = loadstring(source)
            assert(type(chunk) == "function", compileError or "module compilation failed")
            local loaded, reason = chunk()
            assert(loaded ~= false, reason or "module returned false")
            assert(type(Core.Modules.registry) == "table" and Core.Modules.registry[entry.Id],
                "entry did not register its declared module Id")
            return true
        end)
        if ok then
            state.loaded[entry.Id] = true
            registered = registered + 1
            log(entry.Name .. " registered")
        else
            failed = failed + 1
            log(entry.Id .. " failed (isolated): " .. tostring(result))
        end
    end
end

log("complete: registered=" .. registered .. " skipped=" .. skipped .. " failed=" .. failed)
return true, { registered = registered, skipped = skipped, failed = failed }
