-- BRAWL EMPIRE | Diagnostic Lab Agent v0.3.0-test
-- TEST only. Passive observation: never fires remotes or invokes game methods.
-- Snapshot data is split into bounded events to stay below the API payload limit.

local ENDPOINT = "https://brawl-empire-api-test.brawlempire26.workers.dev"
local VERSION = "0.3.0-test"
local MAX_CHUNK_BYTES = 3600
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
    warn("[BE Diagnostic] Delta no expone request/http_request; no se enviaron datos.")
    return
end

local function post(path, body)
    local response = httpRequest({
        Url = ENDPOINT .. path,
        Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = HttpService:JSONEncode(body)
    })
    if type(response) ~= "table" then error("Respuesta HTTP invalida del executor") end
    local status = tonumber(response.StatusCode or response.Status or 0) or 0
    local responseBody = response.Body or response.body or ""
    if status < 200 or status >= 300 then
        error("HTTP " .. tostring(status) .. ": " .. tostring(responseBody):sub(1, 160))
    end
    if responseBody == "" then return {} end
    return HttpService:JSONDecode(responseBody)
end

local gameName = "Unknown Game"
pcall(function()
    local info = MarketplaceService:GetProductInfo(game.PlaceId)
    if info and type(info.Name) == "string" then gameName = info.Name end
end)

local ok, result = pcall(function()
    return post("/diagnostics/ingest/start", {
        gameId = gameName, placeId = tostring(game.PlaceId),
        universeId = tostring(game.GameId), version = VERSION, executor = "Delta"
    })
end)
if not ok or type(result) ~= "table" or not result.sessionId or not result.token then
    warn("[BE Diagnostic] No se pudo abrir sesion: " .. tostring(result))
    return
end

local session = { id = result.sessionId, token = result.token }
local stopped = false

local function send(kind, name, payload)
    if stopped then return false end
    local success, err = pcall(function()
        post("/diagnostics/ingest/event", {
            sessionId = session.id, token = session.token,
            kind = kind, name = name, payload = payload or {}
        })
    end)
    if not success then
        warn("[BE Diagnostic] Fallo " .. tostring(name) .. ": " .. tostring(err):sub(1, 170))
        return false
    end
    return true
end

local function safeNames(instances, limit)
    local out = {}
    for _, item in ipairs(instances) do
        if #out >= limit then break end
        out[#out + 1] = { name = tostring(item.Name):sub(1, 70), class = item.ClassName }
    end
    return out
end

local function collectSnapshot()
    local snapshot = {
        placeId = tostring(game.PlaceId), universeId = tostring(game.GameId),
        placeVersion = game.PlaceVersion, services = {}, playerGui = {},
        remoteSummary = {}, eggUi = {}, uiTree = {}
    }

    pcall(function()
        snapshot.services = safeNames(ReplicatedStorage:GetChildren(), 100)
    end)

    pcall(function()
        local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not gui then return end
        snapshot.playerGui = safeNames(gui:GetChildren(), 80)
        local main = gui:FindFirstChild("MainUI")
        local menus = main and main:FindFirstChild("Menus")
        local egg = menus and menus:FindFirstChild("EggDisplayFrame")
        if egg then
            for _, item in ipairs(egg:GetDescendants()) do
                if #snapshot.eggUi >= 60 then break end
                if item:IsA("TextButton") or item:IsA("ImageButton") then
                    local textValue = ""
                    pcall(function()
                        if item:IsA("TextButton") then textValue = item.Text end
                    end)
                    snapshot.eggUi[#snapshot.eggUi + 1] = {
                        name = tostring(item.Name):sub(1, 60), class = item.ClassName,
                        text = tostring(textValue):sub(1, 60), visible = item.Visible
                    }
                end
            end
        end
    end)

    -- Passive inventory only: counts remote classes without exposing remote names or paths.
    pcall(function()
        local visited, events, functions = 0, 0, 0
        for _, item in ipairs(ReplicatedStorage:GetDescendants()) do
            visited = visited + 1
            if visited > 5000 then break end
            if item:IsA("RemoteEvent") then events = events + 1 end
            if item:IsA("RemoteFunction") then functions = functions + 1 end
        end
        snapshot.remoteSummary = {{ descendantsVisited = visited, remoteEvents = events, remoteFunctions = functions, scanCapped = visited > 5000 }}
    end)

    -- Read-only UI inventory; no remotes are invoked and no player identifiers are collected.
    pcall(function()
        local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not gui then return end
        local visited = 0
        for _, item in ipairs(gui:GetDescendants()) do
            visited = visited + 1
            if visited > 250 then break end
            local entry = { name = tostring(item.Name):sub(1, 60), class = item.ClassName, path = item:GetFullName():gsub("^.*PlayerGui", "PlayerGui"):sub(1, 180) }
            if item:IsA("GuiObject") then entry.visible = item.Visible end
            if item:IsA("ScreenGui") then entry.enabled = item.Enabled end
            if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
                pcall(function() entry.text = tostring(item.Text):sub(1, 80) end)
            end
            snapshot.uiTree[#snapshot.uiTree + 1] = entry
        end
        snapshot.uiTreeVisited = visited
        snapshot.uiTreeCapped = visited > 250
    end)
    return snapshot
end

local function sendSnapshot(label, snapshot)
    local sections = { "services", "playerGui", "remoteSummary", "eggUi", "uiTree" }
    local counts = {}
    for _, section in ipairs(sections) do counts[section] = #(snapshot[section] or {}) end

    local okStart = send("snapshot", label .. "_begin", {
        placeId = snapshot.placeId, universeId = snapshot.universeId,
        placeVersion = snapshot.placeVersion, counts = counts,
        remoteSummary = snapshot.remoteSummary or {},
        uiTreeVisited = snapshot.uiTreeVisited or 0,
        uiTreeCapped = snapshot.uiTreeCapped or false,
        agentVersion = VERSION
    })
    if not okStart then return false end

    local totalSent = 0
    for _, section in ipairs(sections) do
        local items = snapshot[section] or {}
        local chunks, current = {}, {}
        for _, item in ipairs(items) do
            local candidate = {}
            for i, old in ipairs(current) do candidate[i] = old end
            candidate[#candidate + 1] = item
            local testPayload = { section = section, index = 999, total = 999, items = candidate }
            if #HttpService:JSONEncode(testPayload) > MAX_CHUNK_BYTES and #current > 0 then
                chunks[#chunks + 1] = current
                current = { item }
            else
                current = candidate
            end
        end
        if #current > 0 then chunks[#chunks + 1] = current end

        for index, chunk in ipairs(chunks) do
            local sent = send("snapshot", label .. "_chunk", {
                section = section, index = index, total = #chunks, items = chunk
            })
            if not sent then return false end
            totalSent = totalSent + #chunk
        end
    end

    return send("snapshot", label .. "_complete", {
        itemCount = totalSent, counts = counts, complete = true
    })
end

send("note", "agent_started", {
    agentVersion = VERSION, captureMode = "passive",
    snapshotMode = "chunked", maxChunkBytes = MAX_CHUNK_BYTES,
    uiTreeLimit = 250, remoteDetails = "counts_only",
    screenshotSupport = "manual UGPhone capture only"
})

local snapshotOk, snapshot = pcall(collectSnapshot)
if snapshotOk then
    local sent = sendSnapshot("initial_game_snapshot", snapshot)
    if sent then
        warn("[BE Diagnostic] Snapshot enviado por bloques. Session: " .. session.id)
    else
        warn("[BE Diagnostic] Sesion conectada, pero uno o mas bloques del snapshot fallaron.")
    end
else
    send("error", "snapshot_failed", { error = tostring(snapshot):sub(1, 220) })
    warn("[BE Diagnostic] Fallo al recopilar snapshot: " .. tostring(snapshot):sub(1, 160))
end

warn("[BE Diagnostic] Telemetria pasiva activa; no se ejecutan remotes.")

task.spawn(function()
    local lastSnapshot = os.clock()
    while not stopped do
        task.wait(30)
        if stopped then break end
        send("heartbeat", "agent_heartbeat", {
            placeId = tostring(game.PlaceId), placeVersion = game.PlaceVersion,
            elapsedSeconds = math.floor(os.clock())
        })
        if os.clock() - lastSnapshot >= 180 then
            local okSnapshot, data = pcall(collectSnapshot)
            if okSnapshot then
                sendSnapshot("periodic_game_snapshot", data)
            else
                send("error", "snapshot_failed", { error = tostring(data):sub(1, 220) })
            end
            lastSnapshot = os.clock()
        end
    end
end)
