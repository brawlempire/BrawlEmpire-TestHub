-- NATIVE TELEPORT PATCH for Modules/RCU.module.lua (not loaded by the hub).
-- Applies to head cc6f27b. Four edits; nothing else changes.

--[[ EDIT 1: in Modules/RCU.module.lua DELETE the whole old function
`function MapNav.activate(info, mapController, mapId)` (it ends right before
`function MapNav.highlight(info)`) and paste this block in its place. ]]

function MapNav.nativeCallback(mapId, expectedName)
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

function MapNav.arrived(entry)
    local character = player.Character
    if not character or type(entry) ~= "table" or typeof(entry.cframe) ~= "CFrame" then return false end
    local ok, pivot = pcall(function() return character:GetPivot() end)
    -- Native teleport was observed to land about 10 studs from the map cframe.
    return ok and (pivot.Position - entry.cframe.Position).Magnitude <= 100
end

--[[ EDIT 2: in the "Go to egg's map" handler REPLACE
        if not mapId and isChristmas2026 then
            local eventMapId = MapNav.findMapId(mapController, "Christmas Event")
            if eventMapId ~= nil then mapId = eventMapId end
        end
WITH: ]]
        local expectedName
        if not mapId and isChristmas2026 then
            -- Confirmed in-game: Christmas Event is map id 0. The native callback's
            -- own definition must also be named "Christmas Event" before it is used.
            mapId = MapNav.findMapId(mapController, "Christmas Event") or 0
            expectedName = "Christmas Event"
        end

--[[ EDIT 3: in the same handler REPLACE
local activated, activationMessage = MapNav.activate(info, mapController, mapId)
WITH: ]]
local activated, activationMessage, nativeEntry = MapNav.activate(info, mapController, mapId, expectedName)

--[[ EDIT 4: in the same handler REPLACE the wait loop's end and the failure check
                until info.current or os.clock() > deadline
                if not info.current then
                    travelStatus.Text = "Teleport not confirmed"
                    ctx.notify("Egg Automation", "The game's native button was activated, but ... try again.", "Warning")
                    return
                end
WITH: ]]
                until info.current or MapNav.arrived(nativeEntry) or os.clock() > deadline
                if not info.current and not MapNav.arrived(nativeEntry) then
                    travelStatus.Text = "Teleport not confirmed"
                    ctx.notify("Egg Automation", "The native teleport callback ran, but arrival at " .. info.name .. " was not confirmed. Try again.", "Warning")
                    return
                end
                info.current = true
