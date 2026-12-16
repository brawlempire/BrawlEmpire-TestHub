-- BRAWL EMPIRE | Diagnostic Lab Agent v0.5.1-test
-- TEST only. Passive inventory: never fires remotes, invokes controller methods, or requires game modules.
-- Captures remote names/paths, controller module names, exposed controller method names, egg UI and bounded GUI state.

local ENDPOINT = "https://brawl-empire-api-test.brawlempire26.workers.dev"
local VERSION = "0.5.1-test"
local MAX_CHUNK_BYTES = 3600
local MAX_SCAN_DESCENDANTS = 20000
local MAX_REMOTES = 700
local MAX_MODULES = 220
local MAX_EGG_UI = 180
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
        Url = ENDPOINT .. path, Method = "POST",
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
local paused = false
local stopped = false
local function send(kind, name, payload)
    if stopped or paused then return false end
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

local function safePath(item)
    local path = ""
    pcall(function() path = item:GetFullName() end)
    return tostring(path):sub(1, 220)
end
local function safeNames(instances, limit)
    local out = {}
    for _, item in ipairs(instances) do
        if #out >= limit then break end
        out[#out + 1] = { name = tostring(item.Name):sub(1, 70), class = item.ClassName, path = safePath(item) }
    end
    return out
end
local function hasTerm(value, terms)
    local s = string.lower(tostring(value or ""))
    for _, term in ipairs(terms) do if string.find(s, term, 1, true) then return true end end
    return false
end

local function collectRemoteInventory(snapshot)
    local visited, events, functions = 0, 0, 0
    for _, item in ipairs(ReplicatedStorage:GetDescendants()) do
        visited = visited + 1
        if visited > MAX_SCAN_DESCENDANTS or #snapshot.remoteInventory >= MAX_REMOTES then break end
        if item:IsA("RemoteEvent") then
            events = events + 1
            snapshot.remoteInventory[#snapshot.remoteInventory + 1] = {
                name = tostring(item.Name):sub(1, 90), class = "RemoteEvent", path = safePath(item)
            }
        elseif item:IsA("RemoteFunction") then
            functions = functions + 1
            snapshot.remoteInventory[#snapshot.remoteInventory + 1] = {
                name = tostring(item.Name):sub(1, 90), class = "RemoteFunction", path = safePath(item)
            }
        end
    end
    snapshot.remoteSummary = {{
        descendantsVisited = visited, remoteEvents = events, remoteFunctions = functions,
        captured = #snapshot.remoteInventory, scanCapped = visited > MAX_SCAN_DESCENDANTS or #snapshot.remoteInventory >= MAX_REMOTES
    }}
end

local function collectControllerModules(snapshot)
    local seen = {}
    local roots = { ReplicatedStorage }
    pcall(function()
        local ps = LocalPlayer:FindFirstChild("PlayerScripts")
        if ps then roots[#roots + 1] = ps end
    end)
    for _, root in ipairs(roots) do
        for _, item in ipairs(root:GetDescendants()) do
            if item:IsA("ModuleScript") and hasTerm(item.Name .. " " .. safePath(item), {"controller", "egg", "hatch", "teleport", "travel", "map"}) then
                local path = safePath(item)
                if not seen[path] and #snapshot.controllerModules < MAX_MODULES then
                    seen[path] = true
                    snapshot.controllerModules[#snapshot.controllerModules + 1] = {
                        name = tostring(item.Name):sub(1, 90), path = path, class = "ModuleScript"
                    }
                end
            end
        end
    end
end

-- Read only already-exposed Knit/controller tables. No require(), GetController(), or method calls.
local function collectExposedControllerMethods(snapshot)
    local roots = {}
    pcall(function()
        if type(getgenv) == "function" then
            local g = getgenv()
            if type(g) == "table" then
                roots[#roots + 1] = g.Knit
                roots[#roots + 1] = g.KnitClient
                roots[#roots + 1] = g.Controllers
            end
        end
    end)
    pcall(function()
        if type(shared) == "table" then
            roots[#roots + 1] = shared.Knit
            roots[#roots + 1] = shared.KnitClient
            roots[#roots + 1] = shared.Controllers
        end
    end)
    roots[#roots + 1] = _G.Knit
    roots[#roots + 1] = _G.Controllers

    local seen = {}
    local function addController(name, controller)
        if type(controller) ~= "table" or not hasTerm(name, {"controller", "egg"}) then return end
        local methods = {}
        pcall(function()
            for key, value in pairs(controller) do
                if type(key) == "string" and type(value) == "function" then
                    methods[#methods + 1] = key:sub(1, 80)
                end
            end
        end)
        table.sort(methods)
        local signature = tostring(name) .. ":" .. table.concat(methods, ",")
        if not seen[signature] then
            seen[signature] = true
            snapshot.controllerMethods[#snapshot.controllerMethods + 1] = {
                controller = tostring(name):sub(1, 90), methods = methods
            }
        end
    end
    for _, root in ipairs(roots) do
        if type(root) == "table" then
            addController("EggController", root.EggController)
            pcall(function()
                if type(root.Controllers) == "table" then
                    for name, controller in pairs(root.Controllers) do addController(tostring(name), controller) end
                end
            end)
            pcall(function()
                for name, controller in pairs(root) do
                    if type(name) == "string" then addController(name, controller) end
                end
            end)
        end
    end
end

local function collectEggUi(snapshot, maxItems)
    local itemLimit = math.min(tonumber(maxItems) or MAX_EGG_UI, MAX_EGG_UI)
    local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not gui then return end
    local descendants = gui:GetDescendants()
    local eggContainers = {}
    for _, item in ipairs(descendants) do
        if hasTerm(item.Name, {"eggdisplay", "eggdisplayframe", "egg"}) then
            eggContainers[#eggContainers + 1] = item
        end
    end
    local selected = {}
    local function capture(item, force)
        if #snapshot.eggUi >= itemLimit then return end
        local isButton = item:IsA("TextButton") or item:IsA("ImageButton")
        local isText = item:IsA("TextLabel") or item:IsA("TextBox")
        local name = tostring(item.Name)
        local textValue = ""
        if isText or item:IsA("TextButton") then pcall(function() textValue = tostring(item.Text) end) end
        if not force and not isButton and not hasTerm(name .. " " .. textValue, {"egg", "hatch", "open", "auto"}) then return end
        local entry = { name = name:sub(1, 70), class = item.ClassName, path = safePath(item) }
        pcall(function() if item:IsA("GuiObject") then entry.visible = item.Visible end end)
        pcall(function() if item:IsA("ScreenGui") then entry.enabled = item.Enabled end end)
        if textValue ~= "" then entry.text = textValue:sub(1, 90) end
        snapshot.eggUi[#snapshot.eggUi + 1] = entry
    end
    for _, container in ipairs(eggContainers) do
        if #snapshot.eggUi >= itemLimit then break end
        capture(container, true)
        pcall(function()
            for _, item in ipairs(container:GetDescendants()) do
                if #snapshot.eggUi >= itemLimit then break end
                -- Prioriza botones y textos; omite frames decorativos para que entren los controles reales.
                capture(item, false)
            end
        end)
    end
    for _, item in ipairs(descendants) do
        if #snapshot.eggUi >= itemLimit then break end
        capture(item, false)
    end
end

local function collectSnapshot()
    local snapshot = {
        placeId = tostring(game.PlaceId), universeId = tostring(game.GameId),
        placeVersion = game.PlaceVersion, services = {}, playerGui = {},
        remoteSummary = {}, remoteInventory = {}, controllerModules = {},
        controllerMethods = {}, eggUi = {}, uiTree = {}
    }
    pcall(function() snapshot.services = safeNames(ReplicatedStorage:GetChildren(), 100) end)
    pcall(function()
        local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if gui then snapshot.playerGui = safeNames(gui:GetChildren(), 80) end
    end)
    pcall(function() collectRemoteInventory(snapshot) end)
    pcall(function() collectControllerModules(snapshot) end)
    pcall(function() collectExposedControllerMethods(snapshot) end)
    pcall(function() collectEggUi(snapshot) end)
    pcall(function()
        local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not gui then return end
        local visited = 0
        for _, item in ipairs(gui:GetDescendants()) do
            visited = visited + 1
            if visited > 350 then break end
            local entry = { name = tostring(item.Name):sub(1, 60), class = item.ClassName, path = safePath(item) }
            if item:IsA("GuiObject") then entry.visible = item.Visible end
            if item:IsA("ScreenGui") then entry.enabled = item.Enabled end
            if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
                pcall(function() entry.text = tostring(item.Text):sub(1, 80) end)
            end
            snapshot.uiTree[#snapshot.uiTree + 1] = entry
        end
        snapshot.uiTreeVisited = visited
        snapshot.uiTreeCapped = visited > 350
    end)
    return snapshot
end

local function sendSnapshot(label, snapshot)
    local sections = { "services", "playerGui", "remoteSummary", "remoteInventory", "controllerModules", "controllerMethods", "eggUi", "uiTree" }
    local counts = {}
    for _, section in ipairs(sections) do counts[section] = #(snapshot[section] or {}) end
    if not send("snapshot", label .. "_begin", {
        placeId = snapshot.placeId, universeId = snapshot.universeId,
        placeVersion = snapshot.placeVersion, counts = counts,
        remoteSummary = snapshot.remoteSummary or {},
        uiTreeVisited = snapshot.uiTreeVisited or 0,
        uiTreeCapped = snapshot.uiTreeCapped or false,
        agentVersion = VERSION
    }) then return false end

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
            if not send("snapshot", label .. "_chunk", { section = section, index = index, total = #chunks, items = chunk }) then return false end
            totalSent = totalSent + #chunk
        end
    end
    return send("snapshot", label .. "_complete", { itemCount = totalSent, counts = counts, complete = true })
end


-- Compact in-game control panel. STOP pauses all collection/transmission; NEW SESSION rotates the session token.
local controlGui, statusLabel
local function setStatus(value)
    if statusLabel then statusLabel.Text = "BRAWL EMPIRE DIAGNOSTICS | " .. value end
end
pcall(function()
    local playerGui = LocalPlayer:WaitForChild("PlayerGui")
    local old = playerGui:FindFirstChild("BEDiagnosticsControl")
    if old then old:Destroy() end
    controlGui = Instance.new("ScreenGui")
    controlGui.Name = "BEDiagnosticsControl"
    controlGui.ResetOnSpawn = false
    controlGui.DisplayOrder = 9999
    controlGui.Parent = playerGui
    local panel = Instance.new("Frame")
    panel.Name = "Panel"
    panel.Size = UDim2.fromOffset(238, 142)
    panel.Position = UDim2.new(0, 12, 0.5, -71)
    panel.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
    panel.BorderSizePixel = 0
    panel.Parent = controlGui
    Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)
    local stroke = Instance.new("UIStroke", panel)
    stroke.Color = Color3.fromRGB(65, 82, 108)
    stroke.Thickness = 1
    statusLabel = Instance.new("TextLabel")
    statusLabel.Size = UDim2.new(1, -16, 0, 30)
    statusLabel.Position = UDim2.fromOffset(8, 5)
    statusLabel.BackgroundTransparency = 1
    statusLabel.Text = "BRAWL EMPIRE DIAGNOSTICS | LIVE"
    statusLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
    statusLabel.TextSize = 11
    statusLabel.Font = Enum.Font.GothamBold
    statusLabel.Parent = panel
    local function makeButton(text, x, y, w, callback, color)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(w, 34)
        b.Position = UDim2.fromOffset(x, y)
        b.BackgroundColor3 = color
        b.Text = text
        b.TextColor3 = Color3.new(1,1,1)
        b.TextSize = 12
        b.Font = Enum.Font.GothamBold
        b.AutoButtonColor = true
        b.Parent = panel
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
        b.MouseButton1Click:Connect(callback)
        return b
    end
    makeButton("STOP", 8, 42, 106, function()
        paused = true
        setStatus("STOPPED")
        warn("[BE Diagnostic] Captura pausada. No se envian eventos.")
    end, Color3.fromRGB(170, 55, 60))
    makeButton("CONTINUE", 122, 42, 108, function()
        paused = false
        setStatus("LIVE")
        warn("[BE Diagnostic] Captura reanudada.")
    end, Color3.fromRGB(38, 130, 90))
    makeButton("NEW SESSION", 8, 84, 222, function()
        local wasPaused = paused
        paused = false
        local okNew, newResult = pcall(function()
            return post("/diagnostics/ingest/start", {
                gameId = gameName, placeId = tostring(game.PlaceId),
                universeId = tostring(game.GameId), version = VERSION, executor = "Delta"
            })
        end)
        if okNew and type(newResult) == "table" and newResult.sessionId and newResult.token then
            session.id, session.token = newResult.sessionId, newResult.token
            setStatus("NEW SESSION")
            send("note", "agent_session_rotated", { agentVersion = VERSION, captureMode = "passive_live" })
            local snapOk, snap = pcall(collectSnapshot)
            if snapOk then sendSnapshot("initial_game_snapshot", snap) end
            setStatus("LIVE")
            warn("[BE Diagnostic] Nueva sesion: " .. tostring(session.id))
        else
            paused = wasPaused
            setStatus(wasPaused and "STOPPED" or "SESSION ERROR")
            warn("[BE Diagnostic] No se pudo crear nueva sesion: " .. tostring(newResult))
        end
    end, Color3.fromRGB(55, 90, 155))
    setStatus("LIVE")
end)

send("note", "agent_started", {
    agentVersion = VERSION, captureMode = "passive_live_read_only", controls = "stop_continue_new_session", liveEventDedup = true,
    snapshotMode = "chunked", maxChunkBytes = MAX_CHUNK_BYTES,
    remoteDetails = "names_paths", remoteScanLimit = MAX_SCAN_DESCENDANTS,
    remoteCaptureLimit = MAX_REMOTES, uiTreeLimit = 350,
    controllerMethods = "already_exposed_tables_only",
    modulePolicy = "no_require_no_execution",
    screenshotSupport = "manual UGPhone capture only"
})

local snapshotOk, snapshot = pcall(collectSnapshot)
if snapshotOk then
    if sendSnapshot("initial_game_snapshot", snapshot) then
        warn("[BE Diagnostic] Snapshot v0.5.1 enviado. Remotes: " .. tostring(#snapshot.remoteInventory) .. " | Session: " .. session.id)
    else
        warn("[BE Diagnostic] Sesion conectada, pero fallaron bloques del snapshot.")
    end
else
    send("error", "snapshot_failed", { error = tostring(snapshot):sub(1, 220) })
    warn("[BE Diagnostic] Fallo al recopilar snapshot: " .. tostring(snapshot):sub(1, 160))
end
warn("[BE Diagnostic] v0.5.1 activo con STOP / CONTINUE / NEW SESSION. Solo observacion; no intercepta ni ejecuta remotes.")


-- Live structural discovery with path-based de-duplication to avoid repeated UI noise.
-- Names and paths only; never hooks, listens to, or invokes remote traffic.
local seenLiveRemotes, seenLiveModules, seenLiveUi = {}, {}, {}
pcall(function()
    ReplicatedStorage.DescendantAdded:Connect(function(item)
        if paused or stopped then return end
        local path = safePath(item)
        if item:IsA("RemoteEvent") or item:IsA("RemoteFunction") then
            local key = item.ClassName .. "|" .. path
            if not seenLiveRemotes[key] then
                seenLiveRemotes[key] = true
                send("snapshot", "remote_discovered_live", {
                    name = tostring(item.Name):sub(1, 90),
                    class = item.ClassName, path = path,
                    observedAt = os.time()
                })
            end
        elseif item:IsA("ModuleScript") and hasTerm(item.Name .. " " .. path, {"egg", "controller", "hatch", "teleport", "travel", "map"}) then
            local key = item.ClassName .. "|" .. path
            if not seenLiveModules[key] then
                seenLiveModules[key] = true
                send("snapshot", "controller_module_discovered_live", {
                    name = tostring(item.Name):sub(1, 90),
                    class = item.ClassName, path = path,
                    observedAt = os.time()
                })
            end
        end
    end)
end)
pcall(function()
    local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if gui then
        gui.DescendantAdded:Connect(function(item)
            if paused or stopped then return end
            local name = tostring(item.Name)
            if item:IsA("TextButton") or item:IsA("ImageButton") or hasTerm(name, {"egg", "hatch", "teleport", "travel", "map"}) then
                local path = safePath(item)
                local key = item.ClassName .. "|" .. path
                if not seenLiveUi[key] then
                    seenLiveUi[key] = true
                    local textValue, visible, enabled = "", nil, nil
                    pcall(function()
                        if item:IsA("TextButton") then textValue = tostring(item.Text) end
                        if item:IsA("GuiObject") then visible = item.Visible end
                        if item:IsA("ScreenGui") then enabled = item.Enabled end
                    end)
                    send("snapshot", "game_ui_element_added_live", {
                        name = name:sub(1, 80), class = item.ClassName,
                        path = path, text = textValue:sub(1, 100),
                        visible = visible, enabled = enabled,
                        observedAt = os.time()
                    })
                end
            end
        end)
    end
end)

task.spawn(function()
    local lastSnapshot, lastHeartbeat, lastEggScan = os.clock(), 0, 0
    local lastRootPosition = nil
    local lastPositionScan = 0
    local lastEggSignature = ""
    while not stopped do
        task.wait(1)
        if stopped then break end
        if paused then
            setStatus("STOPPED")
        else
        local now = os.clock()
        if now - lastHeartbeat >= 30 then
            send("heartbeat", "agent_heartbeat", {
                placeId = tostring(game.PlaceId), placeVersion = game.PlaceVersion,
                elapsedSeconds = math.floor(now)
            })
            lastHeartbeat = now
        end
        -- Teleport/movement observation: own character root displacement only; no remote interception.
        if now - lastPositionScan >= 1 then
            local root = nil
            pcall(function()
                local character = LocalPlayer.Character
                root = character and character:FindFirstChild("HumanoidRootPart")
            end)
            if root then
                local pos = root.Position
                if lastRootPosition then
                    local delta = (pos - lastRootPosition).Magnitude
                    if delta >= 80 then
                        send("snapshot", "player_displacement_observed", {
                            elapsedSeconds = math.floor(now), distance = math.floor(delta),
                            from = { x = math.floor(lastRootPosition.X), y = math.floor(lastRootPosition.Y), z = math.floor(lastRootPosition.Z) },
                            to = { x = math.floor(pos.X), y = math.floor(pos.Y), z = math.floor(pos.Z) },
                            classification = "large_displacement_possible_teleport"
                        })
                    end
                end
                lastRootPosition = pos
            end
            lastPositionScan = now
        end
        -- Muestreo ligero cada 5 s; solo registra cuando cambia el estado visible de huevos/hatch.
        if now - lastEggScan >= 5 then
            local state = { eggUi = {} }
            local okEgg = pcall(function() collectEggUi(state, 20) end)
            if okEgg then
                local signature = HttpService:JSONEncode(state.eggUi)
                if signature ~= lastEggSignature then
                    send("snapshot", "egg_ui_state_changed", {
                        elapsedSeconds = math.floor(now), items = state.eggUi
                    })
                    lastEggSignature = signature
                end
            end
            lastEggScan = now
        end
        if now - lastSnapshot >= 90 then
            local okSnapshot, data = pcall(collectSnapshot)
            if okSnapshot then sendSnapshot("periodic_game_snapshot", data)
            else send("error", "snapshot_failed", { error = tostring(data):sub(1, 220) }) end
            lastSnapshot = now
        end
        end
    end
end)
