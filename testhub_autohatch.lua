-- TEST loader: pinned hub + RCU module, with a new Auto Hatch toggle.
-- Temporary: merge into Modules/RCU.module.lua once confirmed in-game.
local env = (getgenv and getgenv()) or _G

local NEW = [==[
    local autoBusy = false
    ui.action(left, "Toggle native Auto Hatch", "Toggle", function()
        if autoBusy then return end
        autoBusy = true
        task.spawn(function()
            local done, problem = pcall(function()
                local function say(msg, kind) ctx.notify("Egg Automation", msg, kind) end
                local E, why = controller("EggController")
                if not E then say("EggController unavailable: " .. short(why), "Error") return end
                currentController, controllerError = E, nil

                local function state()
                    local good, value = pcall(function() return E:isAutoHatching() end)
                    if good then return value and true or false end
                    return nil
                end
                local before = state()
                if before == nil then say("Cannot read Auto Hatch state.", "Error") return end

                local egg
                pcall(function() egg = E:getCurrentEgg() end)
                if not before and (type(egg) ~= "string" or egg == "") then
                    say("Stand near an egg first.", "Warning")
                    return
                end

                local function onScreen(object)
                    while object do
                        if object:IsA("GuiObject") and not object.Visible then return false end
                        if object:IsA("ScreenGui") then return object.Enabled end
                        object = object.Parent
                    end
                    return false
                end

                local button
                if before then
                    -- The game may show a separate stop control while hatching.
                    for _, object in ipairs(player.PlayerGui:GetDescendants()) do
                        if object:IsA("GuiButton")
                            and (object.Name:lower():find("stopautohatch", 1, true)
                                or object.Parent.Name:lower():find("stopautohatch", 1, true))
                            and onScreen(object) then
                            button = object
                            break
                        end
                    end
                end
                button = button or findNativeAutoButton()
                if not button then say("Open the in-game Egg Display first.", "Warning") return end

                local function connectionsOf(name)
                    if type(getconnections) ~= "function" then return nil end
                    local good, list = pcall(function() return getconnections(button[name]) end)
                    if good and type(list) == "table" then return list end
                    return nil
                end

                local function fire(name)
                    if type(firesignal) == "function" then
                        if pcall(function() firesignal(button[name]) end) then return true end
                    end
                    local sent = false
                    for _, connection in ipairs(connectionsOf(name) or {}) do
                        local good = pcall(function() connection:Fire() end)
                        if not good then good = pcall(function() connection.Function() end) end
                        sent = sent or good
                    end
                    return sent
                end

                -- One signal at a time, checking the real state, to avoid double toggles.
                local report = {}
                for _, name in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down", "TouchTap" }) do
                    local list = connectionsOf(name)
                    report[#report + 1] = name .. "=" .. (list and tostring(#list) or "?")
                    if (not list or #list > 0) and fire(name) then
                        if name == "MouseButton1Down" then
                            task.wait(0.1)
                            fire("MouseButton1Up")
                        end
                        for _ = 1, 15 do
                            task.wait(0.1)
                            local now = state()
                            if now ~= nil and now ~= before then
                                hatchState.Text = now and "Active" or "Inactive"
                                say(now and ("Auto Hatch started (" .. name .. ").") or ("Auto Hatch stopped (" .. name .. ")."), "Success")
                                return
                            end
                        end
                    end
                end
                local began = connectionsOf("InputBegan")
                report[#report + 1] = "InputBegan=" .. (began and tostring(#began) or "?")
                report[#report + 1] = "firesignal=" .. tostring(type(firesignal) == "function")
                say("No change. " .. table.concat(report, ", "), "Warning")
            end)
            autoBusy = false
            if not done then ctx.notify("Egg Automation", "Auto Hatch error: " .. short(problem), "Error") end
        end)
    end, { icon = "play", desc = "Uses the game's own Auto button. No direct remotes.", width = 76 })
]==]

env.BE_PATCH = function(source)
    if type(source) ~= "string" then return source end
    local first = source:find('    ui.action(left, "Toggle native Auto Hatch"', 1, true)
    if not first then return source end
    local last = source:find('    ui.action(left, "Inspect egg APIs"', first, true)
    assert(last, "Auto Hatch patch: end marker not found")
    return source:sub(1, first - 1) .. NEW .. source:sub(last)
end

local hub = game:HttpGet("https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/7519e6f8a3ea256269e99f132e8c6608b810f398/testhub.lua")
local hits
hub, hits = hub:gsub("local source = game:HttpGet%(url%)", "local source = game:HttpGet(url); source = getgenv().BE_PATCH(source)")
assert(hits > 0, "Auto Hatch patch: hub load line not found")
return assert(loadstring(hub))()
