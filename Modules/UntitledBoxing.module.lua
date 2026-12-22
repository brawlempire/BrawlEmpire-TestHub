-- BRAWL EMPIRE | Untitled Boxing Game module (V0.1)
-- Practice, reference and manual Ranked tracking only.
-- This module does not inspect opponents, invoke game remotes, or automate PvP inputs.

local function makeTab(ctx, page, title, icon)
    local ui = ctx.ui
    local left = ui.section(page.left, title, icon)
    local right = ui.section(page.right, "Session notes", "book_open")
    return left, right
end

local function buildHome(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Untitled Boxing Game", "activity")
    ui.info(left, "Module version", ctx.version, "info")
    ui.info(left, "Detected PlaceId", tostring(game.PlaceId), "compass")
    ui.info(left, "Detected UniverseId", tostring(game.GameId), "globe")
    ui.info(left, "Platform profile", ctx.settings.platform or "PC", "info")
    ui.info(left, "Combat Lab", "Manual reaction practice", "search")
    ui.info(right, "Supported experience", "PlaceId 13621938427", "circle_check")
    ui.info(right, "Compatibility", "PC and Android interface profiles", "info")
    ui.info(right, "Combat safety", "No automated PvP actions or opponent inspection.", "shield")
    ui.action(left, "Open Controls", "Open", function()
        ctx.notify("UBG", "Choose Controls from the module tabs.", "Info")
    end, { icon = "info", desc = "Quick reference for PC and mobile controls.", width = 72 })
end

local function buildControls(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Controls", "swords")
    local platform = ctx.settings.platform or "PC"
    local profile = ui.info(left, "Active profile", platform, "info")
    ui.dropdown(left, "Platform profile", { "PC", "Android / Mobile" }, function(value)
        ctx.settings.platform = value
        profile.Text = value
        ctx.save()
    end)
    ui.info(left, "PC · Dash", "Space", "compass")
    ui.info(left, "PC · Block", "F", "shield")
    ui.info(left, "PC · Light punch", "M1", "swords")
    ui.info(left, "PC · Heavy punch", "M2", "zap")
    ui.info(left, "PC · Feint", "M2 + M1", "refresh")
    ui.info(left, "PC · Quickstep", "Shift", "compass")
    ui.info(right, "Android / Mobile", "Use the live on-screen controls. The public game description does not specify a complete touch-button map.", "info")
    ui.info(right, "Important", "Controls can change with updates and platform. Verify the current HUD before relying on a binding.", "warning")
    ui.info(right, "Training tip", "Practice one action at a time before combining dash, block and punches.", "graduation-cap")
end

local function buildCombatLab(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Combat Lab", "search")
    local scenarios = { "M1 chain", "M2 / Uppercut", "Ultimate", "Feint", "Dash approach" }
    local scenario = ctx.settings.practiceScenario or scenarios[1]
    local stateLabel = ui.info(left, "Drill status", "Ready", "activity")
    local scenarioLabel = ui.info(left, "Scenario", scenario, "search")
    local lastLabel = ui.info(left, "Last reaction", tostring(ctx.settings.lastReactionMs or 0) .. " ms", "clock")
    local bestLabel = ui.info(left, "Best reaction", tostring(ctx.settings.bestReactionMs or 0) .. " ms", "trophy")
    local countLabel = ui.info(right, "Completed drills", tostring(ctx.settings.drillCount or 0), "activity")
    local sessionLabel = ui.info(right, "Session events", "0 / 150", "list")
    local exportLabel = ui.info(right, "Export status", "No session exported yet.", "clipboard")
    local noteLabel = ui.info(right, "Mode", "Manual event logger. You classify what you observe; no live attack detection.", "shield")
    ui.dropdown(left, "Practice scenario", scenarios, function(value)
        scenario = value
        ctx.settings.practiceScenario = value
        scenarioLabel.Text = value
        ctx.save()
    end)

    local recording, startedAt = false, nil
    local events, MAX_EVENTS = {}, 150
    local function elapsed()
        return startedAt and math.max(0, math.floor((os.clock() - startedAt) * 1000 + 0.5)) or 0
    end
    local function refreshCount()
        sessionLabel.Text = tostring(#events) .. " / " .. tostring(MAX_EVENTS)
    end
    local function addEvent(kind, result)
        if not recording then
            ctx.notify("Combat Logger", "Press Start Recording first.", "Warning")
            return
        end
        if #events >= MAX_EVENTS then
            ctx.notify("Combat Logger", "Session limit reached. Stop and export this session.", "Warning")
            return
        end
        table.insert(events, {
            index = #events + 1,
            timeMs = elapsed(),
            type = kind,
            result = result or "Observed",
        })
        refreshCount()
        stateLabel.Text = "Recorded: " .. kind .. (result and (" / " .. result) or "")
    end

    ctx.onUnload(function()
        recording = false
    end)

    ui.action(left, "Start Recording", "Start", function()
        events, startedAt, recording = {}, os.clock(), true
        refreshCount()
        stateLabel.Text = "Recording..."
        exportLabel.Text = "Session in progress."
        ctx.notify("Combat Logger", "Recording started. Mark each event manually.", "Success")
    end, { icon = "circle", desc = "Starts a fresh manual session; previous unsaved events are cleared.", width = 82 })

    ui.action(left, "Stop Recording", "Stop", function()
        if not recording then
            stateLabel.Text = "Not recording."
            return
        end
        recording = false
        stateLabel.Text = "Stopped — " .. tostring(#events) .. " events"
        exportLabel.Text = "Ready to export " .. tostring(#events) .. " events."
        ctx.notify("Combat Logger", "Recording stopped.", "Success")
    end, { icon = "square", desc = "Stops the session timer and event capture.", width = 82 })

    ui.action(left, "Mark M1", "M1", function() addEvent("M1") end,
        { icon = "swords", desc = "Tap when the opponent performs an M1 attack or chain.", width = 58 })
    ui.action(left, "Mark M2", "M2", function() addEvent("M2") end,
        { icon = "zap", desc = "Tap when the opponent performs an M2 heavy attack.", width = 58 })
    ui.action(left, "Mark Uppercut", "Uppercut", function() addEvent("Uppercut") end,
        { icon = "arrow_up", desc = "Tap when the opponent performs an uppercut.", width = 76 })
    ui.action(left, "Dodge Result: Normal", "Normal", function() addEvent("Dodge", "Normal") end,
        { icon = "move", desc = "Mark a normal dodge result.", width = 70 })
    ui.action(left, "Dodge Result: Perfect", "Perfect", function() addEvent("Dodge", "Perfect") end,
        { icon = "check", desc = "Mark a Perfect Dodge result.", width = 70 })
    ui.action(left, "Dodge Result: Failed", "Failed", function() addEvent("Dodge", "Failed") end,
        { icon = "x", desc = "Mark a missed or unsuccessful dodge.", width = 70 })

    ui.action(right, "Export Session", "Export", function()
        if recording then
            ctx.notify("Combat Logger", "Stop the recording before exporting.", "Warning")
            return
        end
        if #events == 0 then
            ctx.notify("Combat Logger", "There are no events to export.", "Warning")
            return
        end
        local lines = {
            "BRAWL EMPIRE - UBG COMBAT SESSION",
            "PlaceId: " .. tostring(game.PlaceId),
            "Events: " .. tostring(#events),
            "Duration: " .. tostring(events[#events].timeMs) .. " ms",
            "Note: manually marked observations; not automatic game telemetry.",
            "----------------------------------------",
        }
        for _, event in ipairs(events) do
            table.insert(lines, string.format("%03d | %7d ms | %-9s | %s",
                event.index, event.timeMs, event.type, event.result))
        end
        local report = table.concat(lines, "\n")
        local env = (getgenv and getgenv()) or _G
        local copier = env.setclipboard or env.toclipboard or setclipboard or toclipboard
        if type(copier) == "function" then
            local ok, err = pcall(copier, report)
            if ok then
                exportLabel.Text = "Copied to clipboard (" .. tostring(#events) .. " events)."
                ctx.notify("Combat Logger", "Session copied to clipboard.", "Success")
                return
            end
            exportLabel.Text = "Clipboard failed: " .. tostring(err)
        else
            exportLabel.Text = "Clipboard API unavailable. " .. tostring(#events) .. " events retained until this tab unloads."
        end
        stateLabel.Text = "Export ready — clipboard unavailable."
        ctx.notify("Combat Logger", "Clipboard is unavailable in this executor. Session remains visible in the logger count.", "Warning")
    end, { icon = "clipboard", desc = "Copies a timestamped text report using the executor clipboard API when available.", width = 82 })

    ui.info(right, "How to use", "Start Recording, mark opponent attacks and your dodge outcomes, Stop Recording, then Export Session.", "info")
    ui.info(right, "Important", "Buttons are manual labels only. The logger does not detect attacks, inspect opponents or automate dodges.", "shield")

    local generation, cueAt, waiting, ready = 0, nil, false, false
    ctx.onUnload(function()
        generation = generation + 1
        waiting, ready = false, false
    end)
    ui.action(left, "Start reaction drill", "Start", function()
        generation = generation + 1
        local run = generation
        waiting, ready, cueAt = true, false, nil
        stateLabel.Text = "Wait for the cue..."
        noteLabel.Text = "Scenario: " .. scenario .. ". React only when the cue appears."
        local delaySeconds = math.random(9, 22) / 10
        task.delay(delaySeconds, function()
            if run ~= generation or not waiting or not stateLabel.Parent then return end
            waiting, ready, cueAt = false, true, os.clock()
            stateLabel.Text = "CUE: " .. scenario .. " — REACT!"
        end)
    end, { icon = "activity", desc = "Shows a randomized visual cue for a manual reaction test.", width = 72 })
    ui.action(left, "React to cue", "React", function()
        if waiting then
            waiting, ready = false, false
            generation = generation + 1
            stateLabel.Text = "False start — wait for the cue."
            return
        end
        if not ready or not cueAt then
            stateLabel.Text = "No active cue. Start a drill first."
            return
        end
        local reaction = math.max(0, math.floor((os.clock() - cueAt) * 1000 + 0.5))
        ready, cueAt = false, nil
        ctx.settings.lastReactionMs = reaction
        ctx.settings.drillCount = (tonumber(ctx.settings.drillCount) or 0) + 1
        if (tonumber(ctx.settings.bestReactionMs) or 0) == 0 or reaction < ctx.settings.bestReactionMs then
            ctx.settings.bestReactionMs = reaction
        end
        lastLabel.Text = tostring(reaction) .. " ms"
        bestLabel.Text = tostring(ctx.settings.bestReactionMs) .. " ms"
        countLabel.Text = tostring(ctx.settings.drillCount)
        stateLabel.Text = "Recorded reaction: " .. tostring(reaction) .. " ms"
        ctx.save()
    end, { icon = "zap", desc = "Tap after the visual cue. Early taps count as false starts.", width = 72 })
end
local function buildStyles(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Styles", "info")
    ui.info(left, "Style reference", "Use this page as a personal study notebook; verify current style details in-game.", "info")
    ui.info(left, "Matchup notes", "Record range, pressure, recovery and habits you observe during fair play.", "info")
    ui.info(right, "Meta status", "No live tier ranking is asserted by this V0.1 module.", "info")
    ui.info(right, "Suggested review", "Compare your own results by style before changing your Ranked strategy.", "activity")
end

local function buildRanked(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Ranked Tracker", "trophy")
    local wins = ui.info(left, "Wins", tostring(ctx.settings.rankedWins or 0), "check")
    local losses = ui.info(left, "Losses", tostring(ctx.settings.rankedLosses or 0), "x")
    local draws = ui.info(left, "Draws", tostring(ctx.settings.rankedDraws or 0), "minus")
    local total = ui.info(left, "Matches recorded", tostring(ctx.settings.rankedTotal or 0), "activity")
    local result = ctx.settings.lastRankedResult or "Win"
    ui.dropdown(left, "Match result", { "Win", "Loss", "Draw" }, function(value)
        result = value
    end)
    ui.action(left, "Save match result", "Record", function()
        if result == "Win" then ctx.settings.rankedWins = (ctx.settings.rankedWins or 0) + 1
        elseif result == "Loss" then ctx.settings.rankedLosses = (ctx.settings.rankedLosses or 0) + 1
        else ctx.settings.rankedDraws = (ctx.settings.rankedDraws or 0) + 1 end
        ctx.settings.rankedTotal = (ctx.settings.rankedTotal or 0) + 1
        ctx.settings.lastRankedResult = result
        wins.Text = tostring(ctx.settings.rankedWins)
        losses.Text = tostring(ctx.settings.rankedLosses)
        draws.Text = tostring(ctx.settings.rankedDraws)
        total.Text = tostring(ctx.settings.rankedTotal)
        ctx.save()
        ctx.notify("Ranked Tracker", result .. " recorded.", "Success")
    end, { icon = "save", desc = "Manual record only; no Ranked data is read from the game.", width = 76 })
    ui.info(right, "Data source", "Your manual entries, saved locally in Hub settings.", "info")
    ui.info(right, "Privacy", "No opponent data, remotes or private game state is collected.", "shield")
end

local function buildSettings(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Settings", "settings")
    ui.toggle(left, "Show practice reminders", "Keeps the module's training guidance enabled.", ctx.settings.reminders ~= false, function(value)
        ctx.settings.reminders = value
        ctx.save()
    end, "bell")
    ui.action(left, "Reset training statistics", "Reset", function()
        ctx.settings.drillCount = 0
        ctx.settings.lastReactionMs = 0
        ctx.settings.bestReactionMs = 0
        ctx.save()
        ctx.notify("Combat Lab", "Training statistics reset.", "Success")
    end, { icon = "refresh", desc = "Clears reaction-drill counts and times.", width = 76 })
    ui.action(left, "Reset Ranked records", "Reset", function()
        ctx.settings.rankedWins = 0
        ctx.settings.rankedLosses = 0
        ctx.settings.rankedDraws = 0
        ctx.settings.rankedTotal = 0
        ctx.save()
        ctx.notify("Ranked Tracker", "Manual records reset.", "Success")
    end, { icon = "refresh", desc = "Clears your manually recorded match results.", width = 76 })
    ui.info(right, "Saved settings", "Training and Ranked records persist through the Hub's module settings.", "save")
    ui.info(right, "Automation", "Automatic dodging, blocking, counters and attacks are not part of this module.", "shield")
end

local definition = {
    Id = "untitled-boxing-game",
    Name = "Untitled Boxing Game",
    Version = "0.1.0-test",
    Api = 1,
    Tier = "premium",
    GameIds = { 4730278139 },
    PlaceIds = { 13621938427 },
    Icon = "activity",
    Defaults = {
        platform = "PC",
        practiceScenario = "M1 chain",
        drillCount = 0,
        lastReactionMs = 0,
        bestReactionMs = 0,
        rankedWins = 0,
        rankedLosses = 0,
        rankedDraws = 0,
        rankedTotal = 0,
        lastRankedResult = "Win",
        reminders = true,
    },
    Tabs = {
        { Name = "UBG Home", Icon = "activity", Build = buildHome },
        { Name = "Controls", Icon = "swords", Build = buildControls },
        { Name = "Combat Lab", Icon = "search", Build = buildCombatLab },
        { Name = "Styles", Icon = "info", Build = buildStyles },
        { Name = "Ranked", Icon = "trophy", Build = buildRanked },
        { Name = "Settings", Icon = "settings", Build = buildSettings },
    },
}

local env = (getgenv and getgenv()) or _G
local Core = env.BrawlEmpire
if type(Core) ~= "table" or type(Core.Modules) ~= "table" or type(Core.Modules.register) ~= "function" then
    warn("[BrawlEmpire UBG] Core API unavailable.")
    return false, "Core API unavailable"
end
local ok, result = Core.Modules.register(definition)
if not ok then
    warn("[BrawlEmpire UBG] Registration failed: " .. tostring(result))
    return false, result
end
if Core.Modules.booted then
    local loaded, reason = Core.Modules.load(definition.Id)
    if not loaded then return false, reason end
end
return true
