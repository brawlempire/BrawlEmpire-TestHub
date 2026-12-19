-- BRAWL EMPIRE | RCU module loader with native-teleport overlay (TEST branch)
-- Loads the pinned base Modules/RCU.module.lua and applies the small, verified edits from
-- Modules/patches/RCU_native_teleport.patch.lua at load time. Every anchor must match exactly once;
-- otherwise the overlay is NOT applied and the unpatched base is loaded (old behaviour, with a warning).
-- The last two edits add the "Auto route" button (map -> egg -> Auto Hatch) without touching the three existing actions.
-- Retire this file once the edits are folded into RCU.module.lua.
local BASE_SHA = "cc6f27b82f7b88d17f5df6df777ff9ac6ee3726b"
local BASE_URL = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/" .. BASE_SHA .. "/Modules/RCU.module.lua"

local source = game:HttpGet(BASE_URL)
assert(type(source) == "string" and #source > 1000, "RCU base module download failed")
source = source:gsub("\r\n", "\n")

local function count(text, needle)
    local n, from = 0, 1
    while true do
        local s, e = string.find(text, needle, from, true)
        if not s then return n end
        n, from = n + 1, e + 1
    end
end

local NEW_ACTIVATE = [===[function MapNav.nativeCallback(mapId, expectedName)
    -- The game builds one callback per unlocked map in TeleportFrame.setupFrames
    -- (nested prototype #2). Each live closure captures its map id in upvalue 2
    -- and the map definition (with cframe) in upvalue 3. Verified in Delta 1.1.
    if type(mapId) ~= "number" then return nil, "Invalid map id" end
    if not (debug and type(debug.getproto) == "function" and type(debug.getupvalues) == "function") then
        return nil, "This executor cannot read the game's native teleport callbacks"
    end
    local okRequire, frame = pcall(function()
        return require(player.PlayerScripts.Client.Components.UI.Frames.TeleportFrame)
    end)
    if not okRequire or type(frame) ~= "table" or type(frame.setupFrames) ~= "function" then
        return nil, "Native TeleportFrame is unavailable"
    end
    local okProto, callbacks = pcall(debug.getproto, frame.setupFrames, 2, true)
    if not okProto or type(callbacks) ~= "table" then
        return nil, "Native map callbacks could not be read"
    end
    for _, callback in pairs(callbacks) do
        if type(callback) == "function" then
            local okUps, ups = pcall(debug.getupvalues, callback)
            if okUps and type(ups) == "table" and ups[2] == mapId
                and type(ups[3]) == "table" and typeof(ups[3].cframe) == "CFrame"
                and (expectedName == nil or ups[3].name == expectedName) then
                return callback, ups[3]
            end
        end
    end
    return nil, "No native teleport callback for this map. It may be locked; open the Teleport menu once and try again"
end

function MapNav.activate(info, mapController, mapId, expectedName)
    -- Runs only the game's own callback for exactly this map. No button clicks,
    -- signals or fallbacks to other maps. Callback success is not arrival:
    -- the caller must confirm the position/map afterwards.
    local callback, entry = MapNav.nativeCallback(mapId, expectedName)
    if not callback then return false, entry end
    local ok, err = pcall(callback)
    if not ok then return false, "Native teleport callback failed: " .. short(err) end
    return true, "Native teleport callback invoked", entry
end

-- PROVISIONAL: 100 studs is a guess from one measurement (10 studs after a native teleport).
-- It is only a secondary check; the primary check is MapController's current map.
MapNav.ARRIVAL_RADIUS = 100

function MapNav.arrived(entry)
    local character = player.Character
    if not character or type(entry) ~= "table" or typeof(entry.cframe) ~= "CFrame" then return false end
    local ok, pivot = pcall(function() return character:GetPivot() end)
    return ok and (pivot.Position - entry.cframe.Position).Magnitude <= MapNav.ARRIVAL_RADIUS
end

]===]

local EDITS = {
    { [===[        if not mapId and isChristmas2026 then
            local eventMapId = MapNav.findMapId(mapController, "Christmas Event")
            if eventMapId ~= nil then mapId = eventMapId end
        end]===],
      [===[        local expectedName
        if not mapId and isChristmas2026 then
            -- Christmas Event is map id 0 (confirmed in-game). The native callback's own
            -- definition must also be named "Christmas Event" before it is used.
            mapId = MapNav.findMapId(mapController, "Christmas Event") or 0
            expectedName = "Christmas Event"
        end]===] },
    { [===[local activated, activationMessage = MapNav.activate(info, mapController, mapId)]===],
      [===[local activated, activationMessage, nativeEntry = MapNav.activate(info, mapController, mapId, expectedName)]===] },
    { [===[ctx.notify("Egg Automation", "Native teleport requested: " .. info.name, "Info")]===],
      [===[ctx.notify("Egg Automation", "Native teleport callback invoked: " .. info.name, "Info")]===] },
    { [===[until info.current or os.clock() > deadline]===],
      [===[until info.current or MapNav.arrived(nativeEntry) or os.clock() > deadline]===] },
    { [===[                if not info.current then
                    travelStatus.Text = "Teleport not confirmed"
                    ctx.notify("Egg Automation", "The game's native button was activated, but the map did not change. Check whether " .. info.name .. " is unlocked and try again.", "Warning")
                    return
                end]===],
      [===[                if not info.current and not MapNav.arrived(nativeEntry) then
                    travelStatus.Text = "Teleport not confirmed"
                    ctx.notify("Egg Automation", "The native teleport callback ran, but arrival at " .. info.name .. " was not confirmed. Try again.", "Warning")
                    return
                end
                info.current = true]===] },
    { [===[desc = "Activates the selected map's real native Teletransportarse button, then verifies the map change."]===],
      [===[desc = "Runs the game's own native teleport callback for the selected egg's map, then verifies arrival."]===] },
    { [===[ui.action(left, "Go to egg's map", "Go", function()]===],
      [===[-- Auto route (test-branch overlay): remember the callbacks of the three existing actions so a
    -- single button can run them in order. The original actions themselves are not modified.
    local routeSteps = {}
    local routeBaseAction = ui.action
    pcall(function()
        ui.action = function(...)
            local _, title, _, callback = ...
            if type(title) == "string" and type(callback) == "function" then routeSteps[title] = callback end
            return routeBaseAction(...)
        end
    end)
    ui.action(left, "Go to egg's map", "Go", function()]===] },
    { [===[end, { icon = "play", desc = "Uses the game's own Auto button. No direct remotes.", width = 76 })]===],
      [===[end, { icon = "play", desc = "Uses the game's own Auto button. No direct remotes.", width = 76 })
    pcall(function() ui.action = routeBaseAction end)

    -- One button: native map teleport -> walk to the selected egg -> Auto Hatch once the game reports
    -- an egg in range. Each step is the existing action; the next one starts only after a real result.
    local routeRun = 0
    ui.action(left, "Auto route: map → egg → Auto Hatch", "Run", function()
        local eggName = selectedEgg
        if not eggName then
            ctx.notify("Egg Automation", "Select an egg first.", "Warning")
            return
        end
        local goMap = routeSteps["Go to egg's map"]
        local goEgg = routeSteps["Travel to selected egg"]
        local toggleAuto = routeSteps["Toggle native Auto Hatch"]
        if not (goMap and goEgg and toggleAuto) then
            ctx.notify("Egg Automation", "Auto route unavailable: a required step was not registered.", "Error")
            return
        end
        routeRun += 1
        local myRoute = routeRun
        task.spawn(function()
            local stepRun = nil
            local function cancelled()
                -- A newer route, Stop egg travel or any other travel command cancels this route.
                return myRoute ~= routeRun or (stepRun ~= nil and stepRun ~= travelRun)
            end
            local function finish(message, kind)
                if myRoute == routeRun then
                    travelStatus.Text = message
                    ctx.notify("Egg Automation", message, kind)
                end
            end
            local function runStep(fn, label, good, bad, seconds)
                local marker = "Route: " .. label
                travelStatus.Text = marker
                local before = travelRun
                fn()
                if travelRun == before and travelStatus.Text == marker then
                    return "fail", label .. " step did not start"
                end
                stepRun = travelRun
                local deadline = os.clock() + seconds
                while os.clock() < deadline do
                    if cancelled() then return "cancelled" end
                    local text = travelStatus.Text
                    for _, prefix in ipairs(good) do
                        if string.sub(text, 1, #prefix) == prefix then return "ok", text end
                    end
                    for _, prefix in ipairs(bad) do
                        if string.sub(text, 1, #prefix) == prefix then return "fail", text end
                    end
                    task.wait(0.25)
                end
                return "timeout", travelStatus.Text
            end

            -- 1) Map: the existing native teleport step (it skips itself when already on the map).
            local result, detail = runStep(goMap, "map", { "On map: " },
                { "Map locked", "Native teleport unavailable", "Teleport not confirmed", "Invalid egg mapping" }, 45)
            if result == "cancelled" then return end
            if result ~= "ok" then
                local hint = detail == "Native teleport unavailable"
                    and " Open the Teleport menu on the egg's world tab and run the route again." or ""
                finish("Auto route stopped at the map step: " .. tostring(detail) .. "." .. hint, "Warning")
                return
            end

            -- 2) Walk to the egg. Right after a teleport the egg may not be streamed in yet: retry briefly.
            local attempts = 0
            repeat
                attempts += 1
                result, detail = runStep(goEgg, "egg", { "Arrived near ", "Already in range" },
                    { "Egg not loaded", "Position unavailable", "Character unavailable", "No reachable path",
                      "Path interrupted", "Character changed", "Reached path end" }, 180)
                if result == "fail" and detail == "Egg not loaded" and attempts < 8 then
                    local resume = os.clock() + 1.5
                    while os.clock() < resume do
                        if cancelled() then return end
                        task.wait(0.25)
                    end
                    result = "retry"
                end
            until result ~= "retry"
            if result == "cancelled" then return end
            if result ~= "ok" then
                finish("Auto route stopped at the egg step: " .. tostring(detail) .. ".", "Warning")
                return
            end

            -- 3) Auto Hatch: only when the game itself reports an egg in range and its Auto button is usable.
            local E, eggWhy = controller("EggController")
            if not E then
                finish("Auto route stopped: EggController unavailable (" .. short(eggWhy) .. ").", "Error")
                return
            end
            local current, seenEgg
            local readyDeadline = os.clock() + 8
            while os.clock() < readyDeadline do
                if cancelled() then return end
                local okEgg, value = pcall(function() return E:getCurrentEgg() end)
                if okEgg and type(value) == "string" and value ~= "" then
                    seenEgg = value
                    if findNativeAutoButton() then
                        current = value
                        break
                    end
                end
                task.wait(0.25)
            end
            if not current then
                if seenEgg then
                    finish("Near " .. seenEgg .. ", but the Egg Display's Auto button is not available. Open the Egg Display and use Toggle native Auto Hatch.", "Warning")
                else
                    finish("Arrived, but the game does not report an egg in range. Auto Hatch was not started.", "Warning")
                end
                return
            end
            if type(eggs) == "table" and eggs[current] ~= nil and current ~= eggName then
                -- The game reports a DIFFERENT known egg in range: do not hatch the wrong one.
                finish("Near " .. current .. ", but you selected " .. eggName .. ". Auto Hatch was not started. Move closer to " .. eggName .. " and use Toggle native Auto Hatch.", "Warning")
                return
            end
            local okState, active = pcall(function() return E:isAutoHatching() end)
            if not okState then
                finish("Auto route stopped: cannot read the Auto Hatch state.", "Error")
                return
            end
            if active then
                finish("Auto route complete: Auto Hatch was already active near " .. current .. ".", "Success")
                return
            end
            toggleAuto()
            local startDeadline = os.clock() + 6
            while os.clock() < startDeadline do
                if cancelled() then return end
                task.wait(0.25)
                local okNow, now = pcall(function() return E:isAutoHatching() end)
                if okNow and now then
                    finish("Auto route complete: Auto Hatch started near " .. current .. ".", "Success")
                    return
                end
            end
            finish("Arrived near " .. current .. ", but Auto Hatch did not start. Use Toggle native Auto Hatch.", "Warning")
        end)
    end, { icon = "navigation", desc = "Runs Go to egg's map, Travel to selected egg and Toggle native Auto Hatch in order, checking each result. Stop egg travel cancels it.", width = 76 })]===] },
    { [===[        local isChristmas2026 = normalizedEggName:find("christmas", 1, true)
            and normalizedEggName:find("2026", 1, true)]===],
      [===[        -- The three Christmas Event eggs (Snowman, Christmas 2026, Elf) are paid in Christmas candy and have
        -- no requiredMap; their currency identifies them even if the game renames them.
        local isChristmas2026 = (type(definition) == "table" and definition.currency == "christmasCandy")
            or (normalizedEggName:find("christmas", 1, true) and normalizedEggName:find("2026", 1, true))]===] },
    { [===[entries[#entries + 1] = { name = tostring(name), cost = cost }]===],
      [===[local candy = type(definition) == "table" and definition.currency == "christmasCandy"
        entries[#entries + 1] = { name = tostring(name), cost = cost, candy = candy }]===] },
    { [===[        local aHoliday = a.name:lower():find("christmas", 1, true) and a.name:find("2026", 1, true)
        local bHoliday = b.name:lower():find("christmas", 1, true) and b.name:find("2026", 1, true)
        -- Keep the active Christmas 2026 event egg as the only final entry.
        if aHoliday ~= bHoliday then return not aHoliday end]===],
      [===[        local aHoliday = a.candy or (a.name:lower():find("christmas", 1, true) and a.name:find("2026", 1, true)) and true or false
        local bHoliday = b.candy or (b.name:lower():find("christmas", 1, true) and b.name:find("2026", 1, true)) and true or false
        -- Keep the Christmas Event eggs (Christmas candy) grouped at the end, cheapest first.
        if aHoliday ~= bHoliday then return not aHoliday end]===] },
    { [===[local label = entry.name .. "  —  " .. costText]===],
      [===[local label = entry.name .. "  —  " .. costText .. (entry.candy and " candy" or "")]===] },
    { [===[selectedMap.Text = tostring(definition.requiredMap or "Unknown")]===],
      [===[selectedMap.Text = tostring(definition.requiredMap or (definition.currency == "christmasCandy" and "0 · Christmas Event" or "Unknown"))]===] },
}

local function applyOverlay(text)
    -- Edit 1: replace the old MapNav.activate (button/signal based) with the native callback code.
    local a = string.find(text, "function MapNav.activate(info, mapController, mapId)", 1, true)
    local b = string.find(text, "function MapNav.highlight(info)", 1, true)
    if not a or not b or b <= a then return nil, "MapNav.activate region not found" end
    if count(text, "function MapNav.activate(info, mapController, mapId)") ~= 1
        or count(text, "function MapNav.highlight(info)") ~= 1 then
        return nil, "MapNav anchors are not unique"
    end
    if not string.find(string.sub(text, a, b - 1), "click:Activate()", 1, true) then
        return nil, "MapNav.activate is not the expected old version"
    end
    text = string.sub(text, 1, a - 1) .. NEW_ACTIVATE .. string.sub(text, b)
    -- Edits 2+: exact single-occurrence replacements.
    for index, edit in ipairs(EDITS) do
        if count(text, edit[1]) ~= 1 then return nil, "edit #" .. index .. " anchor mismatch" end
        local s, e = string.find(text, edit[1], 1, true)
        text = string.sub(text, 1, s - 1) .. edit[2] .. string.sub(text, e + 1)
    end
    return text
end

local patched, reason = applyOverlay(source)
if patched then
    source = patched
else
    warn("[Brawl Empire] RCU native teleport overlay NOT applied: " .. tostring(reason))
end

local chunk, compileError = loadstring(source)
assert(chunk, compileError or "RCU module compilation failed")
return chunk(...)
