-- BRAWL EMPIRE | Diagnostic Lab Agent
-- TEST only. Passive telemetry: does not fire remotes, invoke game methods, or alter gameplay.
-- Session data is scoped to one game run and expires automatically.

local ENDPOINT = "https://brawl-empire-api-test.brawlempire26.workers.dev"
local VERSION = "0.1.0-test"
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local LocalPlayer = Players.LocalPlayer

local function getRequest()
    if type(request) == "function" then return request end
    if type(http_request) == "function" then return http_request end
    if type(syn) == "table" and type(syn.request) == "function" then return syn.request end
    if type(http) == "table" and type(http.request) == "function" then return http.request end
    return nil
end

local httpRequest = getRequest()
if not httpRequest then
    warn("[BE Diagnostic] This Delta build does not expose request/http_request. No data was sent.")
    return
end

local function post(path, body)
    local encoded = HttpService:JSONEncode(body)
    local response = httpRequest({
        Url = ENDPOINT .. path,
        Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = encoded
    })
    if type(response) ~= "table" then error("HTTP executor returned an invalid response") end
    local status = tonumber(response.StatusCode or response.Status or 0) or 0
    local responseBody = response.Body or response.body or ""
    if status < 200 or status >= 300 then
        error("HTTP " .. tostring(status) .. ": " .. tostring(responseBody):sub(1, 180))
    end
    return HttpService:JSONDecode(responseBody)
end

local gameName = "Unknown Game"
pcall(function()
    local info = MarketplaceService:GetProductInfo(game.PlaceId)
    if info and type(info.Name) == "string" then gameName = info.Name end
end)

local session
local ok, result = pcall(function()
    return post("/diagnostics/ingest/start", {
        gameId = gameName,
        placeId = tostring(game.PlaceId),
        universeId = tostring(game.GameId),
        version = VERSION,
        executor = "Delta"
    })
end)

if not ok or type(result) ~= "table" or not result.sessionId or not result.token then
    warn("[BE Diagnostic] Could not open a session: " .. tostring(result))
    return
end

session = {
    id = result.sessionId,
    token = result.token
}

local stopped = false
local function send(kind, name, payload)
    if stopped then return false end
    local success, err = pcall(function()
        post("/diagnostics/ingest/event", {
            sessionId = session.id,
            token = session.token,
            kind = kind,
            name = name,
            payload = payload or {}
        })
    end)
    if not success then
        warn("[BE Diagnostic] Upload failed: " .. tostring(err):sub(1, 180))
        return false
    end
    return true
end

local function safeNames(instances, limit)
    local out = {}
    for _, item in ipairs(instances) do
        if #out >= limit then break end
        out[#out + 1] = {
            name = tostring(item.Name):sub(1, 80),
            class = item.ClassName
        }
    end
    return out
end

local function collectSnapshot()
    local snapshot = {
        placeId = tostring(game.PlaceId),
        universeId = tostring(game.GameId),
        placeVersion = game.PlaceVersion,
        services = {},
        playerGui = {},
        remotes = {},
        eggUi = {}
    }

    local roots = {}
    pcall(function()
        snapshot.services = safeNames(ReplicatedStorage:GetChildren(), 100)
    end)

    pcall(function()
        local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if gui then
            snapshot.playerGui = safeNames(gui:GetChildren(), 80)
            local main = gui:FindFirstChild("MainUI")
            if main then
                local menus = main:FindFirstChild("Menus")
                local egg = menus and menus:FindFirstChild("EggDisplayFrame")
                if egg then
                    local count = 0
                    for _, item in ipairs(egg:GetDescendants()) do
                        if item:IsA("TextButton") or item:IsA("ImageButton") then
                            count = count + 1
                            if count > 35 then break end
                            local textValue = ""
                            pcall(function()
                                if item:IsA("TextButton") then textValue = item.Text end
                            end)
                            snapshot.eggUi[#snapshot.eggUi + 1] = {
                                name = tostring(item.Name):sub(1, 70),
                                class = item.ClassName,
                                text = tostring(textValue):sub(1, 80),
                                visible = item.Visible
                            }
                        end
                    end
                end
            end
        end
    end)

    pcall(function()
        for _, child in ipairs(ReplicatedStorage:GetChildren()) do
            local lower = string.lower(child.Name)
            if string.find(lower, "remote") or string.find(lower, "network") or string.find(lower, "event") then
                roots[#roots + 1] = child
            end
        end
        local count = 0
        for _, root in ipairs(roots) do
            local descendants = root:GetDescendants()
            for _, item in ipairs(descendants) do
                if item:IsA("RemoteEvent") or item:IsA("RemoteFunction") then
                    count = count + 1
                    if count > 120 then break end
                    snapshot.remotes[#snapshot.remotes + 1] = {
                        name = tostring(item.Name):sub(1, 90),
                        class = item.ClassName,
                        path = tostring(item.Parent and item.Parent.Name or ""):sub(1, 70)
                    }
                end
            end
            if count > 120 then break end
        end
    end)

    return snapshot
end

send("note", "agent_started", {
    agentVersion = VERSION,
    captureMode = "passive",
    screenshotSupport = "not exposed to Lua agent; UGPhone manual captures remain separate"
})

local snapshotOk, snapshot = pcall(collectSnapshot)
if snapshotOk then
    send("snapshot", "initial_game_snapshot", snapshot)
else
    send("error", "snapshot_failed", { error = tostring(snapshot):sub(1, 240) })
end

warn("[BE Diagnostic] Connected. Session: " .. session.id)
warn("[BE Diagnostic] Passive telemetry active; no remotes or game methods will be invoked.")

task.spawn(function()
    local lastSnapshot = os.clock()
    while not stopped do
        task.wait(30)
        if stopped then break end
        send("heartbeat", "agent_heartbeat", {
            placeId = tostring(game.PlaceId),
            placeVersion = game.PlaceVersion,
            elapsedSeconds = math.floor(os.clock())
        })
        if os.clock() - lastSnapshot >= 180 then
            local okSnapshot, data = pcall(collectSnapshot)
            if okSnapshot then
                send("snapshot", "periodic_game_snapshot", data)
            else
                send("error", "snapshot_failed", { error = tostring(data):sub(1, 240) })
            end
            lastSnapshot = os.clock()
        end
    end
end)

