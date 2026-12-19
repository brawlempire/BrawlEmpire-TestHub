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
            Commit = "b95d9af1490ffe5acf23bc21374b277c11288ced",
        },
        {
            Id = "untitled-boxing-game",
            Name = "Untitled Boxing Game",
            Api = 1,
            GameIds = { 4730278139 },
            PlaceIds = { 13621938427 },
            Entry = "Modules/UntitledBoxing.loader.lua",
            Commit = "de8500f6f80d3ad43a63a0ddbcc181ac89785ebf",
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
    for i = 1, #list do
        if list[i] == value then return true end
    end
    return false
end

local function validIdList(list, field)
    if list == nil then return true, 0 end
    if type(list) ~= "table" then return false, 0, field .. " must be an array" end
    local n, count = #list, 0
    for key in pairs(list) do
        if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or key > n then
            return false, 0, field .. " must be a dense array"
        end
        count = count + 1
    end
    if count ~= n or n == 0 then
        return false, 0, field .. " must be a non-empty dense array"
    end
    for i = 1, n do
        local value = list[i]
        if type(value) ~= "number" or value <= 0 or value % 1 ~= 0 then
            return false, 0, field .. " must contain only positive integer IDs"
        end
    end
    return true, n
end

local function matches(entry)
    local gameMatch = entry.GameIds ~= nil and contains(entry.GameIds, game.GameId)
    local placeMatch = entry.PlaceIds ~= nil and contains(entry.PlaceIds, game.PlaceId)
    -- Match the Core's policy: a declared GameId OR PlaceId may authorize the experience.
    return gameMatch or placeMatch
end

local function validEntry(entry)
    if type(entry) ~= "table" then return false, "entry is not a table" end
    if type(entry.Id) ~= "string" or #entry.Id > 40 or not entry.Id:match("^[%w_%-]+$") then
        return false, "invalid Id"
    end
    if type(entry.Name) ~= "string" or entry.Name == "" then return false, "missing Name" end
    if type(entry.Api) ~= "number" or entry.Api < 1 or entry.Api % 1 ~= 0 then return false, "Api must be a positive integer" end
    if type(entry.Entry) ~= "string" or not entry.Entry:match("^[%w%._/%-]+%.lua$") then
        return false, "invalid Entry path"
    end
    if entry.Entry:find("..", 1, true) or entry.Entry:sub(1, 1) == "/" then
        return false, "Entry path traversal is not allowed"
    end
    if type(entry.Commit) ~= "string" or not entry.Commit:match("^[%da-fA-F]+$") or #entry.Commit ~= 40 then
        return false, "Commit must be a 40-character SHA"
    end
    local gameOk, gameCount, gameWhy = validIdList(entry.GameIds, "GameIds")
    if not gameOk and entry.GameIds ~= nil then return false, gameWhy end
    local placeOk, placeCount, placeWhy = validIdList(entry.PlaceIds, "PlaceIds")
    if not placeOk and entry.PlaceIds ~= nil then return false, placeWhy end
    if gameCount == 0 and placeCount == 0 then
        return false, "at least one non-empty GameIds or PlaceIds list is required"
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
