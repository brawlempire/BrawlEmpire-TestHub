-- BRAWL EMPIRE | RCU module loader with native-teleport overlay (TEST branch)
-- Loads the pinned base Modules/RCU.module.lua and applies the small, verified edits from
-- Modules/patches/RCU_native_teleport.patch.lua at load time. Every anchor must match exactly once;
-- otherwise the overlay is NOT applied and the unpatched base is loaded (old behaviour, with a warning).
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
