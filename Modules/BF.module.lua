-- BRAWL EMPIRE | Blox Fruits module (TEST)
-- UI rebuild checkpoint: preserve registered features and the working farm controller.
-- TEST module: Blox Fruits live data, local ESP, movement, quest routing and standard PvE combat.
-- Quest acceptance follows the game StartQuest flow; attacks use CombatController, never forged hit registration.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer

local function valueAt(root, name, fallback)
    local item = root and root:FindFirstChild(name)
    if not item then return fallback end
    local ok, value = pcall(function() return item.Value end)
    if ok and value ~= nil then return value end
    return fallback
end

local function dataFolder()
    return player:FindFirstChild("Data")
end

-- Live-verified in Blox Fruits: Workspace attribute MAP reports "Sea3".
-- Never infer the active sea from level; over-levelled players can remain in earlier seas.
local function detectSea()
    local raw = workspace:GetAttribute("MAP")
    if type(raw) ~= "string" then return "Unknown" end
    local compact = string.lower(string.gsub(raw, "[%s_%-]", ""))
    if compact == "sea1" or compact == "firstsea" then return "Sea 1" end
    if compact == "sea2" or compact == "secondsea" then return "Sea 2" end
    if compact == "sea3" or compact == "thirdsea" then return "Sea 3" end
    return "Unknown"
end

local function seaForQuestSeries(entries)
    local highest = 0
    for _, quest in ipairs(type(entries) == "table" and entries or {}) do
        highest = math.max(highest, tonumber(quest.LevelReq) or 0)
    end
    if highest <= 700 then return "Sea 1" end
    if highest <= 1500 then return "Sea 2" end
    return "Sea 3"
end

local function readSnapshot()
    local data = dataFolder()
    local stats = data and data:FindFirstChild("Stats")
    local fruitStats = stats and stats:FindFirstChild("Demon Fruit")
    local tools = {}
    local seen = {}
    local function collect(container)
        if not container then return end
        for _, item in ipairs(container:GetChildren()) do
            if item:IsA("Tool") and not seen[item.Name] then
                seen[item.Name] = true
                local level = valueAt(item, "Level", nil)
                local tooltip = tostring(item.ToolTip or "")
                table.insert(tools, {
                    name = item.Name,
                    kind = tooltip ~= "" and tooltip or "Unclassified",
                    mastery = tonumber(level) or 0,
                })
            end
        end
    end
    collect(player:FindFirstChildOfClass("Backpack"))
    collect(player.Character)
    table.sort(tools, function(a, b)
        if a.kind == b.kind then return a.name < b.name end
        return a.kind < b.kind
    end)
    local statNames = { "Melee", "Defense", "Sword", "Gun", "Demon Fruit" }
    local statValues = {}
    for _, name in ipairs(statNames) do
        statValues[name] = tonumber(valueAt(stats and stats:FindFirstChild(name), "Level", 0)) or 0
    end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local health = humanoid and math.max(0, math.floor(humanoid.Health)) or 0
    local maxHealth = humanoid and math.max(0, math.floor(humanoid.MaxHealth)) or 0
    return {
        health = health,
        maxHealth = maxHealth,
        characterReady = character ~= nil and humanoid ~= nil,
        level = tonumber(valueAt(data, "Level", 0)) or 0,
        sea = detectSea(),
        beli = tonumber(valueAt(data, "Beli", 0)) or 0,
        fragments = tonumber(valueAt(data, "Fragments", 0)) or 0,
        race = tostring(valueAt(data, "Race", "Unknown")),
        fruit = tostring(valueAt(data, "DevilFruit", "None")),
        spawn = tostring(valueAt(data, "SpawnPoint", "Not set")),
        seaEvents = tonumber(valueAt(data, "SeaEventsCleared", 0)) or 0,
        fruitMastery = tonumber(valueAt(fruitStats, "Level", 0)) or 0,
        stats = statValues,
        tools = tools,
    }
end

local function recommendedQuest(level, activeSea, goal)
    local module = ReplicatedStorage:FindFirstChild("Quests")
    if not module then return nil end
    local ok, catalog = pcall(require, module)
    if not ok or type(catalog) ~= "table" then return nil end
    local best
    for series, entries in pairs(catalog) do
        if type(entries) == "table" and seaForQuestSeries(entries) == activeSea then
            for index, quest in ipairs(entries) do
                local required = tonumber(quest.LevelReq)
                local taskTable = type(quest.Task) == "table" and quest.Task or {}
                local total, targetText = 0, {}
                for enemy, amount in pairs(taskTable) do
                    local count = tonumber(amount) or 0
                    total = total + count
                    table.insert(targetText, tostring(enemy) .. " × " .. tostring(count))
                end
                local beli = tonumber(quest.Reward and quest.Reward.Beli) or 0
                local repeatable = quest.MeetsRequirements == nil
                if repeatable and total > 1 and required and required <= level and beli > 0 then
                    local score = goal == "Beli Priority" and (beli / total) or required
                    local bestScore = best and best.score or -1
                    if score > bestScore or (score == bestScore and required > (best and best.required or -1)) then
                        table.sort(targetText)
                        best = {
                            series = tostring(series), index = index,
                            name = tostring(quest.Name or series), required = required,
                            targets = #targetText > 0 and table.concat(targetText, ", ") or "See in-game quest",
                            task = taskTable, total = total,
                            exp = tonumber(quest.Reward and quest.Reward.Exp) or 0,
                            beli = beli, score = score,
                        }
                    end
                end
            end
        end
    end
    return best
end

local function makeTab(ctx, page, title, icon)
    local ui = ctx.ui
    return ui.section(page.left, title, icon), ui.section(page.right, "Live reference", "book_open")
end

local activeFeatureStates = {}
local activeFeatureSubscribers = {}

local function refreshActiveFeatureSubscribers()
    local names = {}
    for name, enabled in pairs(activeFeatureStates) do
        if enabled then table.insert(names, name) end
    end
    table.sort(names)
    local summary = #names == 0 and "No active features" or table.concat(names, " · ")
    for label in pairs(activeFeatureSubscribers) do label.Text = summary end
end

local function setActiveFeature(name, enabled)
    activeFeatureStates[name] = enabled == true
    refreshActiveFeatureSubscribers()
end

local function buildHome(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Blox Fruits Dashboard", "compass")
    local level = ui.info(left, "Level", "Reading…", "activity")
    local sea = ui.info(left, "Active Sea", "Reading Workspace.MAP…", "waves")
    local fruit = ui.info(left, "Blox Fruit", "Reading…", "flame")
    local race = ui.info(left, "Race", "Reading…", "users")
    local active = ui.info(left, "Active Features", "No active features", "activity")
    activeFeatureSubscribers[active] = true
    local function refresh()
        local s = readSnapshot()
        level.Text, sea.Text, fruit.Text, race.Text = tostring(s.level), s.sea, s.fruit, s.race
        refreshActiveFeatureSubscribers()
    end
    refresh()
    local seaConnection = workspace:GetAttributeChangedSignal("MAP"):Connect(refresh)
    local characterConnection = player.CharacterAdded:Connect(function() task.defer(refresh) end)
    ctx.onUnload(function()
        activeFeatureSubscribers[active] = nil
        pcall(function() seaConnection:Disconnect() end)
        pcall(function() characterConnection:Disconnect() end)
    end)
    ui.action(left, "Refresh player snapshot", "Refresh", refresh, {
        icon = "refresh", desc = "Refresh your level, active sea, Blox Fruit and race.", width = 78
    })
end

local function buildQuestPlanner(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Quest Planner", "map")
    local levelLabel = ui.info(left, "Your level", "Reading…", "activity")
    local seaLabel = ui.info(left, "Active Sea", "Reading Workspace.MAP…", "waves")
    local questLabel = ui.info(left, "Suggested quest", "Reading catalog…", "book_open")
    local requirementLabel = ui.info(left, "Required level", "—", "info")
    local targetsLabel = ui.info(left, "Targets", "—", "target")
    local rewardLabel = ui.info(right, "Quest reward", "—", "trophy")
    local sourceLabel = ui.info(right, "Catalog source", "ReplicatedStorage.Quests (read-only)", "database")
    local limitation = ui.info(right, "Navigation", "This planner does not accept quests, teleport, attack or claim rewards.", "shield")
    local function refresh()
        local s = readSnapshot()
        local quest = recommendedQuest(s.level, s.sea, "Level + Beli")
        levelLabel.Text, seaLabel.Text = tostring(s.level), s.sea
        if quest then
            questLabel.Text = quest.name
            requirementLabel.Text = tostring(quest.required)
            targetsLabel.Text = quest.targets
            rewardLabel.Text = tostring(quest.exp) .. " EXP · " .. tostring(quest.beli) .. " Beli"
        else
            questLabel.Text, requirementLabel.Text, targetsLabel.Text, rewardLabel.Text =
                "Catalog unavailable", "—", "Check the in-game quest board", "—"
        end
    end
    refresh()
    local seaConnection = workspace:GetAttributeChangedSignal("MAP"):Connect(refresh)
    ctx.onUnload(function() pcall(function() seaConnection:Disconnect() end) end)
    ui.action(left, "Refresh quest recommendation", "Refresh", refresh, {
        icon = "refresh", desc = "Highest repeatable, non-boss quest at or below your level.", width = 82
    })
end


-- TEST farm: single-target rotating Fast Attack, guarded Heartbeat Bring Mob, and group-centred hover.
local function buildFarmRoute(ctx, page)
    local ui = ctx.ui
    local left = ui.section(page.left, "Farming", "swords")
    local selectedWeapon = "Melee"
    if selectedWeapon ~= "Melee" and selectedWeapon ~= "Sword" then
        selectedWeapon = "Melee"
        ctx.settings.farmWeapon = selectedWeapon
    end
    local farmGoal = "Level + Beli"
    local savedTravelSpeed = tonumber(ctx.settings.farmTravelSpeed)
    local allowedTravelSpeeds = { [200] = true, [400] = true, [600] = true, [800] = true }
    local travelSpeed = allowedTravelSpeeds[savedTravelSpeed] and savedTravelSpeed or 400
    ctx.settings.farmTravelSpeed = travelSpeed
    local fastAttackEnabled = true
    local bringMobEnabled = true
    local autoQuestEnabled = ctx.settings.farmAutoQuest ~= false
    local aerialEnabled = true
    local farmHoverHeight = 30

    local function virtualLabel()
        return { Text = "" }
    end
    local levelLabel, seaLabel = virtualLabel(), virtualLabel()
    local questLabel, routeLabel, npcLabel = virtualLabel(), virtualLabel(), virtualLabel()
    local targetLabel, progressLabel, beliLabel = virtualLabel(), virtualLabel(), virtualLabel()
    local statusLabel, routeLevelLabel, mobLabel = virtualLabel(), virtualLabel(), virtualLabel()
    local rewardLabel, levelCapLabel = virtualLabel(), virtualLabel()

    ui.toggle(left, "Auto Quest", "Accept the next repeatable quest automatically without visiting its quest giver.", autoQuestEnabled, function(value)
        autoQuestEnabled = value
        ctx.settings.farmAutoQuest = value
        ctx.save()
    end, "scroll-text")
    local travelSpeedOptions = { "Slow · 200", "Normal · 400", "Fast · 600", "Ultra · 800 (Risk)" }
    local travelSpeedValues = {
        ["Slow · 200"] = 200,
        ["Normal · 400"] = 400,
        ["Fast · 600"] = 600,
        ["Ultra · 800 (Risk)"] = 800,
    }
    ui.dropdown(left, "Set Travel Speed", travelSpeedOptions, function(value)
        local speed = travelSpeedValues[value]
        if speed then
            travelSpeed = speed
            ctx.settings.farmTravelSpeed = speed
            ctx.save()
        end
    end)

    local farmEnabled, disposed = false, false
    local generation = 0
    local beliAtStart = readSnapshot().beli
    local travelVelocity, travelGyro, travelRoot
    local lastAttackAt, lastError, lastQuestAttempt = 0, nil, 0
    local farmCollisionState = {}
    local bringHeartbeatConnection
    local farmNoclipCharacter
    -- Group farming uses natural aggro only; NPC state is never edited.
    local G = { noclip = false, failed = setmetatable({}, { __mode = "k" }) }

    local function setFarmNoclip(enabled)
        local character = player.Character
        if not enabled then
            for part, original in pairs(farmCollisionState) do
                if part and part.Parent then
                    pcall(function() part.CanCollide = original end)
                end
            end
            table.clear(farmCollisionState)
            farmNoclipCharacter = nil
            return
        end
        if farmNoclipCharacter ~= character then
            setFarmNoclip(false)
            farmNoclipCharacter = character
        end
        if not character then return end
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") then
                if farmCollisionState[part] == nil then
                    farmCollisionState[part] = part.CanCollide
                end
                if part.CanCollide then
                    part.CanCollide = false
                end
            end
        end
    end

    local function stopTravel()
        if travelVelocity then pcall(function() travelVelocity:Destroy() end) end
        if travelGyro then pcall(function() travelGyro:Destroy() end) end
        travelVelocity, travelGyro, travelRoot = nil, nil, nil
    end

    local function stopFarm(reason)
        farmEnabled = false
        setActiveFeature("Auto Farm", false)
        generation = generation + 1
        if bringHeartbeatConnection then
            pcall(function() bringHeartbeatConnection:Disconnect() end)
            bringHeartbeatConnection = nil
        end
        G.batch, G.noclip = nil, false
        stopTravel()
        setFarmNoclip(false)
        statusLabel.Text = reason or "Stopped"
    end

    local lastAuraAttempt, auraWarned, auraCharacter = 0, false, nil

    -- Re-apply Enhancement after every respawn; only call the game's own Buso command.
    local function ensureAura()
        local character = player.Character
        if not character then return false end
        if character ~= auraCharacter then
            auraCharacter = character
            lastAuraAttempt, auraWarned = 0, false
        end
        if character:FindFirstChild("HasBuso") or character:GetAttribute("BusoEnabled") == true then
            auraWarned = false
            return true
        end
        if os.clock() - lastAuraAttempt < 2 then return false end
        lastAuraAttempt = os.clock()
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local comm = remotes and remotes:FindFirstChild("CommF_")
        if not comm then return false end
        local ok, err = pcall(function()
            comm:InvokeServer("Buso")
        end)
        if not ok and not auraWarned then
            auraWarned = true
            warn("[Brawl Empire BF Farm] Aura activation failed: " .. tostring(err))
        end
        local current = player.Character
        return current ~= nil and (
            current:FindFirstChild("HasBuso") ~= nil
            or current:GetAttribute("BusoEnabled") == true
        )
    end

    local function getGuide()
        local module = ReplicatedStorage:FindFirstChild("GuideModule")
        if not module then return nil end
        local ok, guide = pcall(require, module)
        if ok and type(guide) == "table" then return guide end
        return nil
    end

    local function getGuideData()
        local module = ReplicatedStorage:FindFirstChild("GuideModule")
        local dataModule = module and module:FindFirstChild("GuideData")
        if not dataModule then return nil end
        local ok, guideData = pcall(require, dataModule)
        if ok and type(guideData) == "table" then return guideData end
        return nil
    end

    local function findNpcForQuest(guide, quest, origin)
        local bestInfo, bestDistance
        local npcList = guide and guide.Data and guide.Data.NPCList
        if type(npcList) ~= "table" then return nil end
        local questModule = ReplicatedStorage:FindFirstChild("Quests")
        local questOk, catalog = false, nil
        if questModule then questOk, catalog = pcall(require, questModule) end
        local entries = questOk and catalog and catalog[quest.series]
        local activeSea = detectSea()
        if type(entries) ~= "table" or seaForQuestSeries(entries) ~= activeSea then return nil end
        for _, info in pairs(npcList) do
            if type(info) == "table" and type(info.Levels) == "table"
                and table.find(info.Levels, quest.required)
                and typeof(info.Position) == "Vector3" then
                local distance = (info.Position - origin).Magnitude
                if not bestDistance or distance < bestDistance then
                    bestInfo, bestDistance = info, distance
                end
            end
        end
        return bestInfo, bestDistance
    end

    local function activeQuestData()
        local guideData = getGuideData()
        return guideData and guideData.Data and guideData.Data.QuestData or nil
    end

    local function questProgress(info, progress)
        local done, total, remaining = 0, 0, {}
        for enemyName, amount in pairs(type(info.Task) == "table" and info.Task or {}) do
            local required = tonumber(amount) or 0
            local current = math.clamp(tonumber(progress and progress[enemyName]) or 0, 0, required)
            done, total = done + current, total + required
            if current < required then
                table.insert(remaining, { name = tostring(enemyName), count = required - current })
            end
        end
        table.sort(remaining, function(a, b) return a.name < b.name end)
        return done, total, remaining
    end

    local function rootOf(model)
        return model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
    end

    local function liveTargets(enemyName)
        local folder, result = workspace:FindFirstChild("Enemies"), {}
        if not folder then return result end
        for _, enemy in ipairs(folder:GetChildren()) do
            local matches = enemy.Name == enemyName
                or string.sub(enemy.Name, 1, #enemyName + 1) == enemyName .. " "
            if matches then
                local hum, root = enemy:FindFirstChildOfClass("Humanoid"), rootOf(enemy)
                if hum and hum.Health > 0 and root and root:IsA("BasePart") then
                    table.insert(result, enemy)
                end
            end
        end
        return result
    end

    local function nearestModel(models, origin)
        local best, bestDistance
        for _, model in ipairs(models) do
            local root = rootOf(model)
            if root then
                local distance = (root.Position - origin).Magnitude
                if not bestDistance or distance < bestDistance then
                    best, bestDistance = model, distance
                end
            end
        end
        return best
    end

    local function nearestSpawn(enemyName, origin)
        local worldOrigin = workspace:FindFirstChild("_WorldOrigin")
        local folder = worldOrigin and worldOrigin:FindFirstChild("EnemySpawns")
        if not folder then return nil end
        local best, bestDistance
        for _, spawn in ipairs(folder:GetChildren()) do
            if spawn:IsA("BasePart") and string.sub(spawn.Name, 1, #enemyName) == enemyName then
                local distance = (spawn.Position - origin).Magnitude
                if not bestDistance or distance < bestDistance then
                    best, bestDistance = spawn, distance
                end
            end
        end
        return best
    end

    local function noclip(on)
        G.noclip = on
        setFarmNoclip(on)
    end

    local noclipConnection = game:GetService("RunService").Stepped:Connect(function()
        if G.noclip then setFarmNoclip(true) end
    end)
    ctx.onUnload(function() pcall(function() noclipConnection:Disconnect() end) end)

    local function flat(a, b)
        return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
    end

    -- One controller for travel and hover. It is never destroyed on arrival.
    local function drive(goal, maxSpeed)
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root then return nil end
        if root:FindFirstChild("BE_BF_FlyVelocity") then
            stopTravel()
            noclip(false)
            statusLabel.Text = "Pause: disable manual System Fly while Auto Farm moves"
            return nil
        end
        if travelRoot ~= root or not travelVelocity or travelVelocity.Parent ~= root then
            stopTravel()
            travelRoot = root
            travelVelocity = Instance.new("BodyVelocity")
            travelVelocity.Name = "BE_BF_AutoFarmVelocity"
            travelVelocity.MaxForce = Vector3.new(1000000, 1000000, 1000000)
            travelVelocity.P = 50000
            travelVelocity.Parent = root
            travelGyro = Instance.new("BodyGyro")
            travelGyro.Name = "BE_BF_AutoFarmGyro"
            travelGyro.MaxTorque = Vector3.new(1000000, 1000000, 1000000)
            travelGyro.P = 12000
            travelGyro.CFrame = root.CFrame
            travelGyro.Parent = root
        end
        local destination = goal
        if flat(goal, root.Position) > 250 then
            local cruise = goal.Y + 85
            if root.Position.Y < cruise - 7 then
                destination = Vector3.new(root.Position.X, cruise, root.Position.Z)
            else
                destination = Vector3.new(goal.X, root.Position.Y, goal.Z)
            end
        end
        local delta = destination - root.Position
        if delta.Magnitude > 1 then
            travelVelocity.Velocity = delta.Unit * math.min(maxSpeed or travelSpeed, math.max(8, delta.Magnitude * 4))
        else
            travelVelocity.Velocity = Vector3.zero
        end
        if flat(goal, root.Position) > 0.5 then
            travelGyro.CFrame = CFrame.lookAt(root.Position, Vector3.new(goal.X, root.Position.Y, goal.Z))
        end
        return (goal - root.Position).Magnitude
    end

    local function findWeaponTool()
        local character = player.Character
        local backpack = player:FindFirstChildOfClass("Backpack")
        for _, container in ipairs({ character, backpack }) do
            if container then
                for _, item in ipairs(container:GetChildren()) do
                    if item:IsA("Tool") and item.ToolTip == selectedWeapon then
                        return item
                    end
                end
            end
        end
        return nil
    end

    -- Equip the selected class as soon as the character is alive, not only once
    -- an NPC is already inside attack range. This also runs again after respawn.
    local function ensureSelectedWeapon()
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not character or not humanoid or humanoid.Health <= 0 then return false end
        local tool = findWeaponTool()
        if not tool then
            statusLabel.Text = "No " .. selectedWeapon .. " tool found"
            return false
        end
        if tool.Parent == character then return true end
        statusLabel.Text = "Equipping " .. tool.Name
        local ok, err = pcall(function() humanoid:EquipTool(tool) end)
        if not ok then
            statusLabel.Text = "Equip failed: " .. tostring(err)
            return false
        end
        task.wait(0.15)
        return tool.Parent == character
    end

    local attackTarget
    local BATCH_SIZE, BATCH_SPAN, GROUP_RADIUS, FIGHT_RADIUS, MAX_LEAD = 12, 300, 25, 25, 22

    local function alive(model)
        local hum = model and model.Parent and model:FindFirstChildOfClass("Humanoid")
        local part = hum and rootOf(model)
        if hum and hum.Health > 0 and part then return part, hum end
        return nil
    end

    local function buildBatch(models, origin)
        local seed = nearestModel(models, origin)
        if not seed then return false end
        local anchor = rootOf(seed).Position
        local list = {}
        for _, model in ipairs(models) do
            local pos = rootOf(model).Position
            if flat(pos, anchor) <= BATCH_SPAN and math.abs(pos.Y - anchor.Y) <= 40
                and (G.failed[model] or 0) < os.clock() then
                table.insert(list, model)
            end
        end
        table.sort(list, function(a, b)
            return flat(rootOf(a).Position, anchor) < flat(rootOf(b).Position, anchor)
        end)
        while #list > BATCH_SIZE do table.remove(list) end
        G.batch, G.anchor, G.pull = list, anchor, nil
        return #list > 0
    end

    -- Grouped is measured from each NPC's current position, never remembered.
    local function members(radius)
        local near, far, living = {}, {}, 0
        for _, model in ipairs(G.batch) do
            local part = alive(model)
            if part then
                living = living + 1
                if flat(part.Position, G.anchor) <= radius then
                    table.insert(near, model)
                elseif (G.failed[model] or 0) < os.clock() then
                    table.insert(far, model)
                end
            end
        end
        return near, far, living
    end

    local function dropPull(reason)
        G.failed[G.pull.model] = os.clock() + 12
        G.note = reason
        G.pull = nil
    end

    -- Approach one NPC, then lead it back no faster than it can walk.
    local function collect(far, root)
        local pull = G.pull
        if not pull or not table.find(far, pull.model) then
            local model = nearestModel(far, root.Position)
            pull = { model = model, since = os.clock() }
            G.pull = pull
        end
        local part, hum = alive(pull.model)
        if not part then G.pull = nil return end
        local now = os.clock()
        if not pull.leading then
            statusLabel.Text = "Collecting targets" .. (G.note and (" · " .. G.note) or "")
            drive(part.Position + Vector3.new(0, 8, 0))
            if flat(part.Position, root.Position) <= 8 and math.abs(root.Position.Y - part.Position.Y) <= 14 then
                pull.touch = pull.touch or now
                if now - pull.touch >= 1 then
                    pull.leading, pull.start, pull.best, pull.bestAt = true, part.Position, flat(part.Position, G.anchor), now
                end
            elseif now - pull.since > 15 then
                dropPull("one NPC unreachable")
            end
            return
        end
        statusLabel.Text = "Returning to combat position"
        local left = flat(part.Position, G.anchor)
        if left < pull.best - 2 then pull.best, pull.bestAt = left, now end
        if now - pull.bestAt > 5 then
            dropPull(flat(part.Position, pull.start) < 4 and "one NPC ignored aggro" or "one NPC stopped following")
            return
        end
        if flat(part.Position, root.Position) <= MAX_LEAD then
            drive(G.anchor + Vector3.new(0, 8, 0), math.max(10, hum.WalkSpeed * 0.9))
        else
            drive(part.Position + Vector3.new(0, 8, 0), 25)
        end
    end

    local function sendFastHit(target, playerRoot, combo)
        local executorEnv
        if type(getrenv) == "function" then
            local ok, result = pcall(getrenv)
            if ok then executorEnv = result end
        end
        executorEnv = executorEnv or _G
        local runtimeGlobals = type(executorEnv) == "table" and executorEnv._G
        local sendHits = type(runtimeGlobals) == "table" and runtimeGlobals.SendHitsToServer
        if type(sendHits) ~= "function" then
            return false, "SendHitsToServer unavailable"
        end
        local modules = ReplicatedStorage:FindFirstChild("Modules")
        local net = modules and modules:FindFirstChild("Net")
        local registerAttack = net and net:FindFirstChild("RE/RegisterAttack")
        if not registerAttack then
            return false, "RegisterAttack unavailable"
        end
        local humanoid = target and target:FindFirstChildOfClass("Humanoid")
        local head = target and target:FindFirstChild("Head")
        if not humanoid or humanoid.Health <= 0 or not head
            or (head.Position - playerRoot.Position).Magnitude > 60 then
            return false, "Target outside hit-sender range"
        end
        local ok, err = pcall(function()
            registerAttack:FireServer(0.4, combo)
            sendHits(head, {})
        end)
        if not ok then return false, tostring(err) end
        return true, target.Name
    end

    local function bringHeartbeatStep()
        if not farmEnabled or not bringMobEnabled or not G.batch or not G.anchor then return end
        local ownerCheck = isnetworkowner
        if type(ownerCheck) ~= "function" then return end
        for _, model in ipairs(G.batch) do
            local part, humanoid = alive(model)
            if part and humanoid and (part.Position - G.anchor).Magnitude <= 300 then
                local ok, owns = pcall(ownerCheck, part)
                if ok and owns then
                    pcall(function()
                        part.CFrame = CFrame.new(G.anchor)
                        part.AssemblyLinearVelocity = Vector3.zero
                        part.AssemblyAngularVelocity = Vector3.zero
                        part.CanCollide = false
                        humanoid.WalkSpeed = 0
                        humanoid.JumpPower = 0
                    end)
                end
            end
        end
    end

    local function fight(near, root)
        local health, center, count = 0, Vector3.zero, 0
        local inRange = {}
        for _, model in ipairs(near) do
            local part, hum = alive(model)
            if part and hum then
                health = health + hum.Health
                center = center + part.Position
                count = count + 1
                local head = model:FindFirstChild("Head")
                if head and (head.Position - root.Position).Magnitude <= 60 then
                    table.insert(inRange, model)
                end
            end
        end
        if count == 0 then return end
        center = center / count
        G.anchor = center
        drive(center + Vector3.new(0, 30, 0), travelSpeed)

        local now = os.clock()
        if G.count ~= count then G.count, G.health, G.hitAt, G.attackIndex, G.combo = count, health, now, 0, 0 end
        if health < G.health then G.hitAt = now end
        G.health = health

        local sent, detail
        if fastAttackEnabled and #inRange > 0 then
            if now - lastAttackAt >= 0.35 then
                lastAttackAt = now
                G.attackIndex = (G.attackIndex or 0) % #inRange + 1
                G.combo = (G.combo or 0) % 4 + 1
                sent, detail = sendFastHit(inRange[G.attackIndex], root, G.combo)
            else
                sent = true
            end
        elseif fastAttackEnabled then
            sent, detail = false, "No NPC within 60 studs"
        else
            sent = attackTarget(nearestModel(inRange, root.Position))
        end
        if not sent then
            statusLabel.Text = "Fast Attack unavailable · " .. tostring(detail or "checking targets")
        elseif now - G.hitAt > 4 then
            statusLabel.Text = "Sending hits · waiting for server damage confirmation"
        else
            statusLabel.Text = "Attacking group · Fast Attack · " .. count .. " NPCs"
        end
    end

    function attackTarget(target)
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local targetRoot = rootOf(target)
        if not humanoid or humanoid.Health <= 0 or not root or not targetRoot then return false end
        local distance = (targetRoot.Position - root.Position).Magnitude
        local range = selectedWeapon == "Gun" and math.max(attackRange, 35) or attackRange
        if distance > range then return false end

        local flat = Vector3.new(targetRoot.Position.X - root.Position.X, 0, targetRoot.Position.Z - root.Position.Z)
        if flat.Magnitude > 0.1 then
            local facing = CFrame.lookAt(root.Position, root.Position + flat.Unit)
            if travelGyro and travelRoot == root then
                travelGyro.CFrame = facing
            else
                root.CFrame = facing
            end
        end

        local tool = findWeaponTool()
        if not tool then
            statusLabel.Text = "No " .. selectedWeapon .. " tool found"
            return false
        end
        if tool.Parent ~= character then
            statusLabel.Text = "Equipping " .. tool.Name
            local equipped, equipError = pcall(function() humanoid:EquipTool(tool) end)
            if not equipped then
                statusLabel.Text = "Equip failed: " .. tostring(equipError)
                return false
            end
            task.wait(0.35)
        end
        if tool.Parent ~= character then
            statusLabel.Text = "Waiting for " .. tool.Name .. " to equip"
            return false
        end
        -- The game's CombatController owns CanAttack, animation timing and hit detection.
        -- Retry promptly; its own cooldown rejects attempts while an animation is active.
        local attackInterval = 0.12
        if os.clock() - lastAttackAt < attackInterval then return true end
        lastAttackAt = os.clock()

        if selectedWeapon == "Gun" then
            local click = mouse1click
            if type(click) ~= "function" then
                statusLabel.Text = "Gun input unavailable in this executor"
                return false
            end
            click()
        else
            local controllers = ReplicatedStorage:FindFirstChild("Controllers")
            local module = controllers and controllers:FindFirstChild("CombatController")
            if not module then return false end
            local ok, combat = pcall(require, module)
            if not ok or type(combat) ~= "table" or type(combat.Attack) ~= "function" then
                statusLabel.Text = "Native CombatController unavailable"
                return false
            end
            local attackOk, attackError = pcall(function()
                combat:Attack(tool)
            end)
            if not attackOk then
                statusLabel.Text = "CombatController error: " .. tostring(attackError)
                return false
            end
        end
        return true
    end

    local function acceptQuest(quest)
        if os.clock() - lastQuestAttempt < 1.0 then return false end
        lastQuestAttempt = os.clock()
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local comm = remotes and remotes:FindFirstChild("CommF_")
        if not comm then return false end
        local ok, result = pcall(function()
            return comm:InvokeServer("StartQuest", quest.series, quest.index)
        end)
        if not ok then return false end
        return result == 0 or result == 3
    end

    local function runFarm(runId)
        local failures = 0
        while farmEnabled and not disposed and generation == runId do
            local ok, err = pcall(function()
                local snapshot = readSnapshot()
                levelLabel.Text, seaLabel.Text = tostring(snapshot.level), snapshot.sea
                beliLabel.Text = tostring(snapshot.beli - beliAtStart)
                levelCapLabel.Text = snapshot.level >= 2800
                    and "Normal EXP cap · continuing for Beli"
                    or (farmGoal == "Beli Priority" and "Beli-per-NPC priority" or "Level + Beli")

                if snapshot.sea == "Unknown" then
                    stopTravel()
                    setFarmNoclip(false)
                    statusLabel.Text = "Sea unknown · farming paused"
                    return
                end

                local character = player.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                local root = character and character:FindFirstChild("HumanoidRootPart")
                if character ~= G.character then
                    if G.character then G.rebuilding = true end
                    G.character = character
                    G.batch, G.pull, G.note = nil, nil, nil
                    stopTravel()
                    noclip(false)
                end
                if not humanoid or humanoid.Health <= 0 or not root then
                    G.batch, G.rebuilding = nil, true
                    stopTravel()
                    noclip(false)
                    statusLabel.Text = "Rebuilding after death · waiting for respawn"
                    return
                end

                ensureAura()
                if not ensureSelectedWeapon() then return end

                local active = activeQuestData()
                if active and type(active.Info) == "table" then
                    local info = active.Info
                    questLabel.Text = tostring(info.Name or active.InternalQuestName or "Active quest")
                    routeLevelLabel.Text = tostring(info.LevelReq or "—")
                    rewardLabel.Text = tostring(info.Reward and info.Reward.Beli or 0) .. " Beli"
                    local done, total, remaining = questProgress(info, active.Progress)
                    progressLabel.Text = tostring(done) .. " / " .. tostring(total)
                    if #remaining == 0 then
                        G.batch = nil
                        stopTravel()
                        noclip(false)
                        statusLabel.Text = "Objectives complete · waiting for server reward update"
                        return
                    end

                    local enemyName = remaining[1].name
                    targetLabel.Text = enemyName
                    local targets = liveTargets(enemyName)
                    mobLabel.Text = tostring(#targets) .. " alive"
                    if G.enemy ~= enemyName then
                        G.enemy, G.batch, G.note = enemyName, nil, nil
                    end
                    noclip(true)
                    if G.batch and select(3, members(GROUP_RADIUS)) == 0 then G.batch = nil end
                    if not G.batch then
                        statusLabel.Text = (G.rebuilding and "Rebuilding after death · " or "") .. "Searching for targets"
                        if buildBatch(targets, root.Position) then
                            G.rebuilding, G.count = false, nil
                        else
                            local spawn = nearestSpawn(enemyName, root.Position)
                            if spawn then
                                drive(spawn.Position + Vector3.new(0, 20, 0))
                                statusLabel.Text = "Waiting for respawn · " .. enemyName
                            else
                                stopTravel()
                                noclip(false)
                                statusLabel.Text = "No live target or spawn point · waiting"
                            end
                        end
                        return
                    end

                    local near, far = members(GROUP_RADIUS)
                    local fighting = G.count ~= nil
                    if fighting then near, far = members(FIGHT_RADIUS) end
                    if bringMobEnabled then
                        near, far = members(FIGHT_RADIUS)
                        if #near > 0 then
                            G.pull = nil
                            fight(near, root)
                        else
                            statusLabel.Text = "Waiting for NPC network ownership"
                        end
                    elseif #far > 0 and (not fighting or #near == 0) then
                        G.count = nil
                        collect(far, root)
                    elseif #near > 0 then
                        G.pull = nil
                        fight(near, root)
                    else
                        G.batch = nil
                    end
                else
                    G.batch, G.enemy = nil, nil
                    if not autoQuestEnabled then
                        stopTravel()
                        noclip(false)
                        questLabel.Text = "No active quest"
                        statusLabel.Text = "Auto Quest disabled · accept a quest manually"
                        return
                    end
                    local quest = recommendedQuest(snapshot.level, snapshot.sea, farmGoal)
                    if not quest then
                        stopTravel()
                        noclip(false)
                        questLabel.Text, routeLabel.Text = "No repeatable quest found", "—"
                        statusLabel.Text = "No eligible quest in this Sea"
                        return
                    end
                    routeLabel.Text = quest.name
                    questLabel.Text = "No active quest"
                    routeLevelLabel.Text = tostring(quest.required)
                    targetLabel.Text = quest.targets
                    rewardLabel.Text = tostring(quest.beli) .. " Beli · " .. tostring(quest.total) .. " NPCs"
                    progressLabel.Text = "—"

                    stopTravel()
                    noclip(false)
                    acceptQuest(quest)
                end
            end)

            if ok then
                failures = 0
            else
                failures = failures + 1
                if err ~= lastError then
                    lastError = tostring(err)
                    warn("[Brawl Empire BF Farm] " .. lastError)
                end
                if failures >= 5 then
                    stopFarm("Stopped after repeated errors · check game update")
                    pcall(function() ctx.notify("Auto Farm", "Stopped after 5 consecutive errors.", "Warning") end)
                    break
                end
            end
            task.wait(0.1)
        end
        stopTravel()
        noclip(false)
    end

    local function setFarm(value)
        if value and not disposed then
            stopFarm("Restarting Auto Farm")
            farmEnabled = true
            generation = generation + 1
            if bringHeartbeatConnection then
                pcall(function() bringHeartbeatConnection:Disconnect() end)
                bringHeartbeatConnection = nil
            end
            bringHeartbeatConnection = game:GetService("RunService").Heartbeat:Connect(bringHeartbeatStep)
            beliAtStart = readSnapshot().beli
            lastAttackAt = 0
            local runId = generation
            statusLabel.Text = "Starting · reading current quest"
            task.spawn(function() runFarm(runId) end)
        else
            stopFarm("Stopped")
        end
    end

    ui.toggle(left, "Auto Farm Level / Beli", "Automatically farms repeatable NPC quests using the integrated combat and group controller.", false, function(value)
        if value and activeFeatureStates["Auto Deliver Gifts"] then
            ctx.notify("Auto Farm", "Stop Auto Deliver Gifts before starting Auto Farm.", "Warning")
            return
        end
        setFarm(value)
        setActiveFeature("Auto Farm", value)
    end, "swords")

    ctx.onUnload(function()
        disposed = true
        stopFarm("Module unloaded")
    end)

end

-- TEST Boss / Chest automation, isolated from the level-farm controller.
local function buildBossFarm(ctx, page)
    local ui = ctx.ui
    local left = ui.section(page.left, "Boss Farming", "crown")
    local utilities = ui.section(page.right, "Quest & Server", "compass")
    local RunService = game:GetService("RunService")
    local CollectionService = game:GetService("CollectionService")
    local HttpService = game:GetService("HttpService")
    local env = (getgenv and getgenv()) or _G
    local BOSSES = { "Stone", "Hydra Leader", "Kilo Admiral", "Captain Elephant", "Longma", "Cake Queen" }
    local quests = {}
    local questModule = ReplicatedStorage:FindFirstChild("Quests")
    if questModule then
        local ok, catalog = pcall(require, questModule)
        if ok and type(catalog) == "table" then
            for series, stages in pairs(catalog) do
                if type(stages) == "table" then
                    for index, stage in pairs(stages) do
                        local tasks = type(stage) == "table" and stage.Task or nil
                        if type(tasks) == "table" then
                            for name, count in pairs(tasks) do
                                if count == 1 and table.find(BOSSES, name) then
                                    quests[name] = { id = series, index = index, level = tonumber(stage.LevelReq) or math.huge }
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    local state = { boss = false, quest = false, bring = false, fast = false, chest = false, hop = false }
    local selected, weapon, speed = "Todos", "Melee", 300
    local currentBoss, anchor = nil, nil
    local movementConnection, bringConnection, loopRunning
    local disposed, lastHit, combo, lastQuest, lastHop = false, 0, 0, 0, 0
    local missingSince, skipped = nil, setmetatable({}, { __mode = "k" })
    local collisionState = {}
    local lastBossAuraAttempt, bossAuraCharacter = 0, nil
    local function ensureBossAura()
        local c = player.Character
        if not c then return false end
        if c ~= bossAuraCharacter then
            bossAuraCharacter = c
            lastBossAuraAttempt = 0
        end
        if c:FindFirstChild("HasBuso") or c:GetAttribute("BusoEnabled") == true then return true end
        if os.clock() - lastBossAuraAttempt < 2 then return false end
        lastBossAuraAttempt = os.clock()
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local comm = remotes and remotes:FindFirstChild("CommF_")
        if not comm then return false end
        local ok, err = pcall(function() comm:InvokeServer("Buso") end)
        if not ok then warn("[Brawl Empire] Boss Aura activation failed:", err) end
        return c:FindFirstChild("HasBuso") ~= nil or c:GetAttribute("BusoEnabled") == true
    end

    local function character()
        local c = player.Character
        local h = c and c:FindFirstChildOfClass("Humanoid")
        local root = c and c:FindFirstChild("HumanoidRootPart")
        if c and h and root and h.Health > 0 then return c, h, root end
    end
    local function restoreCollision()
        for part, original in pairs(collisionState) do
            if part and part.Parent then pcall(function() part.CanCollide = original end) end
        end
        table.clear(collisionState)
    end
    local moveGoal, moveVelocity, moveGyro, moveRoot
    local moveCruiseY, moveCruiseKey
    local function stopMovement()
        moveGoal = nil
        moveCruiseY, moveCruiseKey = nil, nil
        if movementConnection then pcall(function() movementConnection:Disconnect() end) end
        movementConnection = nil
        if moveVelocity then pcall(function() moveVelocity:Destroy() end) end
        if moveGyro then pcall(function() moveGyro:Destroy() end) end
        moveVelocity, moveGyro, moveRoot = nil, nil, nil
        restoreCollision()
    end
    local function moveTo(position, cruiseKey)
        moveGoal = position
        if cruiseKey ~= nil and moveCruiseKey ~= cruiseKey then
            -- Lock the cruise altitude when a boss is acquired. The boss can move
            -- while we climb; its changing Y must not pull the player into a dive.
            moveCruiseKey = cruiseKey
            moveCruiseY = position.Y + 85
        elseif cruiseKey == nil then
            moveCruiseKey, moveCruiseY = nil, nil
        end
        if movementConnection then return end
        movementConnection = RunService.Heartbeat:Connect(function(dt)
            local c, h, root = character()
            if not c or not moveGoal then return end
            if h.SeatPart then h.Sit = false return end
            for _, part in ipairs(c:GetDescendants()) do
                if part:IsA("BasePart") then
                    if collisionState[part] == nil then collisionState[part] = part.CanCollide end
                    if part.CanCollide then part.CanCollide = false end
                end
            end
            if moveRoot ~= root or not moveVelocity or moveVelocity.Parent ~= root then
                if moveVelocity then pcall(function() moveVelocity:Destroy() end) end
                if moveGyro then pcall(function() moveGyro:Destroy() end) end
                moveRoot = root
                moveVelocity = Instance.new("BodyVelocity")
                moveVelocity.Name = "BE_BF_BossVelocity"
                moveVelocity.MaxForce = Vector3.new(1000000, 1000000, 1000000)
                moveVelocity.P = 50000
                moveVelocity.Parent = root
                moveGyro = Instance.new("BodyGyro")
                moveGyro.Name = "BE_BF_BossGyro"
                moveGyro.MaxTorque = Vector3.new(1000000, 1000000, 1000000)
                moveGyro.P = 12000
                moveGyro.CFrame = root.CFrame
                moveGyro.Parent = root
            end
            if root:FindFirstChild("BE_BF_FlyVelocity") then
                moveVelocity.Velocity = Vector3.zero
                return
            end

            local destination = moveGoal
            local horizontalDistance = Vector3.new(
                moveGoal.X - root.Position.X, 0, moveGoal.Z - root.Position.Z
            ).Magnitude
            if moveCruiseY and horizontalDistance > 250 then
                -- Phase 1: rise vertically first. Do not advance toward the boss
                -- until the Auto Farm cruise altitude (target Y + 85) is reached.
                if root.Position.Y < moveCruiseY - 7 then
                    destination = Vector3.new(root.Position.X, moveCruiseY, root.Position.Z)
                else
                    -- Phase 2: fly in a straight horizontal line at cruise height.
                    destination = Vector3.new(moveGoal.X, moveCruiseY, moveGoal.Z)
                end
            end

            local delta = destination - root.Position
            if delta.Magnitude > 1 then
                moveVelocity.Velocity = delta.Unit * math.min(speed, math.max(8, delta.Magnitude * 4))
            else
                moveVelocity.Velocity = Vector3.zero
            end
            if horizontalDistance > 0.5 then
                moveGyro.CFrame = CFrame.lookAt(
                    root.Position, Vector3.new(moveGoal.X, root.Position.Y, moveGoal.Z)
                )
            end
        end)
    end
    local function findBoss()
        local folders = {}
        local enemies = workspace:FindFirstChild("Enemies")
        if enemies then table.insert(folders, enemies) end
        table.insert(folders, ReplicatedStorage)
        local names = selected == "Todos" and BOSSES or { selected }
        for _, folder in ipairs(folders) do
            for _, name in ipairs(names) do
                local model = folder:FindFirstChild(name)
                if model and model:IsA("Model") then
                    local hum, root = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("HumanoidRootPart")
                    if hum and root and hum.Health > 0 then return model, hum, root end
                end
            end
        end
    end
    local function equipWeapon()
        local c, hum = character()
        if not c then return end
        local backpack = player:FindFirstChildOfClass("Backpack")
        for _, container in ipairs({ c, backpack }) do
            if container then
                for _, tool in ipairs(container:GetChildren()) do
                    if tool:IsA("Tool") and tostring(tool.ToolTip) == weapon then
                        if tool.Parent ~= c then pcall(function() hum:EquipTool(tool) end) end
                        return tool
                    end
                end
            end
        end
    end
    -- Reuse the same server hit sender and validation used by Auto Farm Level / Beli.
    local function fastHit(model, root)
        local executorEnv
        if type(getrenv) == "function" then
            local ok, result = pcall(getrenv)
            if ok then executorEnv = result end
        end
        executorEnv = executorEnv or _G
        local runtimeGlobals = type(executorEnv) == "table" and executorEnv._G
        local sendHits = type(runtimeGlobals) == "table" and runtimeGlobals.SendHitsToServer
        if type(sendHits) ~= "function" then return false, "SendHitsToServer unavailable" end
        local modules = ReplicatedStorage:FindFirstChild("Modules")
        local net = modules and modules:FindFirstChild("Net")
        local registerAttack = net and net:FindFirstChild("RE/RegisterAttack")
        if not registerAttack then return false, "RegisterAttack unavailable" end
        local humanoid = model and model:FindFirstChildOfClass("Humanoid")
        local head = model and model:FindFirstChild("Head")
        if not humanoid or humanoid.Health <= 0 or not head
            or (head.Position - root.Position).Magnitude > 60 then
            return false, "Target outside hit-sender range"
        end
        if os.clock() - lastHit < 0.35 then return true, model.Name end
        lastHit, combo = os.clock(), combo % 4 + 1
        local ok, err = pcall(function()
            registerAttack:FireServer(0.4, combo)
            sendHits(head, {})
        end)
        if not ok then return false, tostring(err) end
        return true, model.Name
    end
    local function takeBossQuest(name)
        local q, data = quests[name], dataFolder()
        if not q or not data or (tonumber(valueAt(data, "Level", 0)) or 0) < q.level or os.clock() - lastQuest < 4 then return end
        local guide = ReplicatedStorage:FindFirstChild("GuideModule")
        local guideData = guide and guide:FindFirstChild("GuideData")
        if guideData then
            local ok, result = pcall(require, guideData)
            if ok and result and result.Data and result.Data.QuestData then
                return
            end
        end
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local comm = remotes and remotes:FindFirstChild("CommF_")
        if not comm then warn("[Brawl Empire] Quest remote unavailable"); return end
        lastQuest = os.clock()
        local ok, result = pcall(function() return comm:InvokeServer("StartQuest", q.id, q.index) end)
        if not ok then warn("[Brawl Empire] Quest error:", result) end
    end
    local function nextChest(origin)
        local best, bestDistance
        for _, chest in ipairs(CollectionService:GetTagged("_ChestTagged")) do
            if chest:IsA("BasePart") and chest.CanTouch and chest:IsDescendantOf(workspace)
                and (skipped[chest] or 0) <= os.clock() then
                local distance = (chest.Position - origin).Magnitude
                if not bestDistance or distance < bestDistance then best, bestDistance = chest, distance end
            end
        end
        return best, bestDistance
    end
    local function serverHop()
        if os.clock() - lastHop < 15 then return end
        lastHop = os.clock()
        local requestFn = env.request or env.http_request or request
        if type(requestFn) ~= "function" then warn("[Brawl Empire] Hop unavailable: HTTP request missing"); return end
        local ok, response = pcall(requestFn, {
            Url = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Asc&limit=100",
            Method = "GET",
        })
        if not ok or not response or response.StatusCode ~= 200 then warn("[Brawl Empire] Hop: server list unavailable"); return end
        local decodedOk, decoded = pcall(function() return HttpService:JSONDecode(response.Body) end)
        if not decodedOk or type(decoded) ~= "table" or type(decoded.data) ~= "table" then
            warn("[Brawl Empire] Hop: invalid server response"); return
        end
        local choices = {}
        for _, server in ipairs(decoded.data) do
            if server.id ~= game.JobId and (tonumber(server.playing) or 0) < (tonumber(server.maxPlayers) or 0) - 1 then
                table.insert(choices, server.id)
            end
        end
        if #choices == 0 then warn("[Brawl Empire] Hop: no free servers"); return end
        local queue = env.queue_on_teleport or env.queueonteleport
        local hubUrl = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/test/bf-module-migration/HubV2.native.lua"
        if type(queue) == "function" then pcall(queue, ('loadstring(game:HttpGet(%q))()'):format(hubUrl)) end
        local browser = ReplicatedStorage:FindFirstChild("__ServerBrowser")
        if not browser then warn("[Brawl Empire] Hop failed: ServerBrowser missing"); return end
        local sent, err = pcall(function() return browser:InvokeServer("teleport", choices[math.random(1, #choices)]) end)
        if not sent then warn("[Brawl Empire] Hop failed:", err) end
    end
    -- Boss Bring mirrors Auto Farm's Bring Mob ownership-safe Heartbeat behavior.
    local function setBring(enabled)
        state.bring = enabled
        if bringConnection then pcall(function() bringConnection:Disconnect() end) end
        bringConnection = nil
        if not enabled then return end
        bringConnection = RunService.Heartbeat:Connect(function()
            if not state.boss or not currentBoss or not anchor then return end
            local bossRoot = currentBoss:FindFirstChild("HumanoidRootPart")
            local bossHumanoid = currentBoss:FindFirstChildOfClass("Humanoid")
            local ownerCheck = isnetworkowner
            if not bossRoot or not bossHumanoid or bossHumanoid.Health <= 0
                or type(ownerCheck) ~= "function" then return end
            local ok, owns = pcall(ownerCheck, bossRoot)
            if ok and owns then
                pcall(function()
                    bossRoot.CFrame = CFrame.new(anchor)
                    bossRoot.AssemblyLinearVelocity = Vector3.zero
                    bossRoot.AssemblyAngularVelocity = Vector3.zero
                    bossRoot.CanCollide = false
                    bossHumanoid.WalkSpeed = 0
                    bossHumanoid.JumpPower = 0
                end)
            end
        end)
    end
    local function step()
        local _, _, root = character()
        if not root then stopMovement(); return end
        if state.boss then ensureBossAura() end
        local boss, hum, bossRoot
        if state.boss then boss, hum, bossRoot = findBoss() end
        if currentBoss and currentBoss ~= boss then
            local previousHum = currentBoss:FindFirstChildOfClass("Humanoid")
            if previousHum and previousHum.Health <= 0 then print("[Brawl Empire] Boss defeated:", currentBoss.Name) end
            currentBoss, anchor = nil, nil
        end
        if boss then
            missingSince = nil
            if currentBoss ~= boss then currentBoss, anchor = boss, bossRoot.Position end
            if state.quest then takeBossQuest(boss.Name) end
            moveTo((state.bring and anchor or bossRoot.Position) + Vector3.new(0, 30, 0), boss)
            local distance = (root.Position - bossRoot.Position).Magnitude
            if distance < 60 then equipWeapon(); if state.fast then fastHit(boss, root) end end
            targetLabel.Text = boss.Name .. " · HP " .. tostring(math.floor(hum.Health))
            distanceLabel.Text = tostring(math.floor(distance)) .. " studs"
            beliLabel.Text = tostring(valueAt(dataFolder(), "Beli", 0))
            return
        end
        if state.boss and state.hop then
            missingSince = missingSince or os.clock()
            if os.clock() - missingSince > 8 then serverHop(); return end
        end
        if state.chest then
            local chest, distance = nextChest(root.Position)
            if chest then
                moveTo(chest.Position)
                if distance < 4 then skipped[chest] = os.clock() + 60 end
                targetLabel.Text, distanceLabel.Text = "Chest", tostring(math.floor(distance)) .. " studs"
                beliLabel.Text = tostring(valueAt(dataFolder(), "Beli", 0))
                return
            end
            targetLabel.Text, distanceLabel.Text = "No loaded chests", "—"
        elseif state.boss then
            targetLabel.Text, distanceLabel.Text = selected, "—"
        end
        stopMovement()
    end
    local function start()
        if loopRunning or disposed then return end
        loopRunning = true
        task.spawn(function()
            while not disposed and (state.boss or state.chest) do
                local ok, err = pcall(step)
                if not ok then warn("[Brawl Empire] Boss Farm error:", err) end
                task.wait(0.1)
            end
            loopRunning, currentBoss, anchor = false, nil, nil
            stopMovement()
        end)
    end
    ui.dropdown(left, "Select Boss", { "Todos", table.unpack(BOSSES) }, function(value) selected, currentBoss, anchor = value, nil, nil end)
    ui.dropdown(left, "Weapon", { "Melee", "Sword" }, function(value) weapon = value end)
    ui.toggle(left, "Auto Boss", "Automatically locates and fights the selected boss using its integrated combat and positioning controller.", false, function(value)
        if value and activeFeatureStates["Auto Deliver Gifts"] then
            ctx.notify("Auto Boss", "Stop Auto Deliver Gifts before starting Auto Boss.", "Warning")
            return
        end
        state.boss, missingSince = value, nil
        state.fast = value
        setBring(value)
        if value then
            start()
        else
            currentBoss, anchor = nil, nil
            stopMovement()
        end
        setActiveFeature("Auto Boss", value)
    end, "crown")
    ui.toggle(utilities, "Auto Quest", "Accept the matching boss quest when no quest is already active.", false, function(value) state.quest = value end, "scroll-text")
    ui.toggle(utilities, "Chest Farm", "Move to nearby loaded chests and continue scanning for the next one.", false, function(value)
        if value and activeFeatureStates["Auto Deliver Gifts"] then
            ctx.notify("Chest Farm", "Stop Auto Deliver Gifts before starting Chest Farm.", "Warning")
            return
        end
        state.chest = value
        if value then start() end
        setActiveFeature("Chest Farm", value)
    end, "box")
    ui.toggle(utilities, "Boss Hop", "Change public server after no selected boss is found for eight seconds.", false, function(value) state.hop = value end, "refresh")
    ctx.onUnload(function()
        disposed = true
        for key in pairs(state) do state[key] = false end
        setBring(false)
        stopMovement()
        setActiveFeature("Auto Boss", false)
        setActiveFeature("Chest Farm", false)
    end)
end

local function buildInventory(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Inventory", "backpack")
    local count = ui.info(left, "Combat tools", "Reading…", "package")
    local list = ui.info(left, "Tool list", "—", "list")
    local categories = ui.info(right, "Categories", "—", "layers")
    local fruit = ui.info(right, "Fruit in data", "—", "flame")
    local mastery = ui.info(right, "Fruit mastery", "—", "award")
    local combatKinds = { Melee = true, Sword = true, Gun = true, ["Blox Fruit"] = true }
    local function refresh()
        local s = readSnapshot()
        local combat = 0
        for _, tool in ipairs(s.tools) do
            if combatKinds[tool.kind] then combat = combat + 1 end
        end
        count.Text = tostring(combat)
        fruit.Text, mastery.Text = s.fruit, tostring(s.fruitMastery)
        local names, kinds = {}, {}
        for _, tool in ipairs(s.tools) do
            table.insert(names, tool.name .. " · " .. tool.kind .. " · " .. tostring(tool.mastery))
            kinds[tool.kind] = (kinds[tool.kind] or 0) + 1
        end
        list.Text = #names > 0 and table.concat(names, " | ") or "No tools found"
        local categoryText = {}
        for kind, amount in pairs(kinds) do table.insert(categoryText, kind .. ": " .. tostring(amount)) end
        table.sort(categoryText)
        categories.Text = #categoryText > 0 and table.concat(categoryText, " · ") or "—"
    end
    refresh()
    ui.action(left, "Refresh inventory", "Refresh", refresh, {
        icon = "refresh", desc = "Lists your own Backpack and Character tools without changing them.", width = 76
    })
end

local function buildBuildPlanner(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Build Planner", "chart-no-axes-combined")
    local labels = {}
    for _, stat in ipairs({ "Melee", "Defense", "Sword", "Gun", "Demon Fruit" }) do
        labels[stat] = ui.info(left, stat, "Reading…", "bar-chart")
    end
    local advice = ui.info(right, "Planning note", "Compare your stat allocation with the weapon or fruit you actually use.", "lightbulb")
    local boundary = ui.info(right, "No automatic respec", "This page never spends Beli, fragments or stat refunds.", "shield")
    local function refresh()
        local s = readSnapshot()
        for stat, label in pairs(labels) do label.Text = tostring(s.stats[stat] or 0) end
    end
    refresh()
    ui.action(left, "Refresh stat allocation", "Refresh", refresh, {
        icon = "refresh", desc = "Read the current stat levels from your player data.", width = 82
    })
end

local function buildProgression(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Progression", "milestone")
    local level = ui.info(left, "Level", "—", "activity")
    local spawn = ui.info(left, "Saved spawn", "—", "map-pin")
    local seaEvents = ui.info(left, "Sea events cleared", "—", "waves")
    local currency = ui.info(right, "Beli / Fragments", "—", "coins")
    local race = ui.info(right, "Race", "—", "users")
    local note = ui.info(right, "Progression systems", "Quests · mastery · races · raids · bosses · sea events · materials · trading.", "book_open")
    local function refresh()
        local s = readSnapshot()
        level.Text, spawn.Text, seaEvents.Text = tostring(s.level), s.spawn, tostring(s.seaEvents)
        currency.Text = tostring(s.beli) .. " / " .. tostring(s.fragments)
        race.Text = s.race
    end
    refresh()
    ui.action(left, "Refresh progression", "Refresh", refresh, {
        icon = "refresh", desc = "Refresh your own progression values.", width = 78
    })
end

local function buildSettings(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Settings", "settings")
    ui.toggle(left, "Show mastery in inventory", "Controls whether mastery values are shown in this module's inventory summary.", ctx.settings.showMastery ~= false, function(value)
        ctx.settings.showMastery = value
        ctx.save()
    end, "award")
    ui.info(right, "Data handling", "All displayed player information is read locally from your own character and data folder.", "shield")
    ui.info(right, "Not included", "Silent aim, aimbot, PvP target selection, automated attacks and anti-cheat evasion.", "shield")
end


local function buildVisuals(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Visuals / ESP", "eye")
    local categories = {
        Players = { color = Color3.fromRGB(80, 190, 255), icon = "users" },
        Fruits = { color = Color3.fromRGB(255, 205, 75), icon = "flame" },
        Chests = { color = Color3.fromRGB(255, 180, 65), icon = "box" },
        Berries = { color = Color3.fromRGB(235, 95, 155), icon = "sprout" },
        Flowers = { color = Color3.fromRGB(170, 120, 255), icon = "sprout" },
        Islands = { color = Color3.fromRGB(90, 220, 150), icon = "map" },
        Mobs = { color = Color3.fromRGB(255, 95, 95), icon = "target" },
    }
    local enabled = {}
    local markers = {}
    local running = true
    local maxDistance = tonumber(ctx.settings.espMaxDistance) or 2500
    local showDistance = ctx.settings.espShowDistance ~= false
    local throughWalls = ctx.settings.espThroughWalls == true
    local player = game:GetService("Players").LocalPlayer
    local players = game:GetService("Players")
    local workspace = game:GetService("Workspace")

    local function rootOf(target)
        if not target or not target.Parent then return nil end
        if target:IsA("BasePart") then return target end
        if target:IsA("Tool") then
            return target:FindFirstChild("Handle") or target:FindFirstChildWhichIsA("BasePart")
        end
        if target:IsA("Model") then
            return target.PrimaryPart
                or target:FindFirstChild("HumanoidRootPart")
                or target:FindFirstChild("Torso")
                or target:FindFirstChild("Head")
                or target:FindFirstChildWhichIsA("BasePart")
        end
        return target:FindFirstChildWhichIsA("BasePart")
    end

    local function addFolderMatches(out, folder, token)
        if not folder then return end
        for _, item in ipairs(folder:GetChildren()) do
            if string.find(string.lower(item.Name), token, 1, true) then
                table.insert(out, item)
            end
        end
    end

    local function targetsFor(category)
        local out = {}
        if category == "Players" then
            for _, other in ipairs(players:GetPlayers()) do
                if other ~= player and other.Character then table.insert(out, other.Character) end
            end
        elseif category == "Fruits" then
            for _, item in ipairs(workspace:GetChildren()) do
                if item:IsA("Tool") and string.find(string.lower(item.Name), "fruit", 1, true) then
                    table.insert(out, item)
                elseif item:IsA("Model") and item:FindFirstChild("Fruit") then
                    table.insert(out, item)
                end
            end
        elseif category == "Chests" then
            local folder = workspace:FindFirstChild("ChestModels")
            if folder then
                for _, item in ipairs(folder:GetChildren()) do table.insert(out, item) end
            end
        elseif category == "Berries" then
            addFolderMatches(out, workspace:FindFirstChild("Berries"), "berry")
            local origin = workspace:FindFirstChild("_WorldOrigin")
            addFolderMatches(out, origin and origin:FindFirstChild("Berries"), "berry")
            addFolderMatches(out, workspace:FindFirstChild("Collectibles"), "berry")
        elseif category == "Flowers" then
            addFolderMatches(out, workspace:FindFirstChild("Flowers"), "flower")
            local origin = workspace:FindFirstChild("_WorldOrigin")
            addFolderMatches(out, origin and origin:FindFirstChild("Flowers"), "flower")
            local map = workspace:FindFirstChild("Map")
            if map then
                for _, item in ipairs(map:GetDescendants()) do
                    if string.find(string.lower(item.Name), "flower", 1, true)
                        and (item:IsA("Model") or item:IsA("BasePart")) then
                        table.insert(out, item)
                    end
                end
            end
        elseif category == "Islands" then
            local origin = workspace:FindFirstChild("_WorldOrigin")
            local locations = origin and origin:FindFirstChild("Locations")
            if locations then
                for _, item in ipairs(locations:GetChildren()) do table.insert(out, item) end
            end
        elseif category == "Mobs" then
            local enemies = workspace:FindFirstChild("Enemies")
            if enemies then
                for _, item in ipairs(enemies:GetChildren()) do
                    local hum = item:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health > 0 then table.insert(out, item) end
                end
            end
        end
        return out
    end

    local function removeMarker(target)
        local entry = markers[target]
        if not entry then return end
        pcall(function() entry.highlight:Destroy() end)
        pcall(function() entry.billboard:Destroy() end)
        markers[target] = nil
    end

    local function makeMarker(target, category, root)
        local config = categories[category]
        local highlight = Instance.new("Highlight")
        highlight.Name = "BE_BF_ESP_Highlight"
        highlight.Adornee = target
        highlight.FillTransparency = 1
        highlight.OutlineTransparency = 0
        highlight.OutlineColor = config.color
        highlight.DepthMode = throughWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
        highlight.Parent = target

        local billboard = Instance.new("BillboardGui")
        billboard.Name = "BE_BF_ESP_Label"
        billboard.Adornee = root
        billboard.Size = UDim2.fromOffset(190, 24)
        billboard.StudsOffset = Vector3.new(0, 3, 0)
        billboard.AlwaysOnTop = true
        billboard.MaxDistance = maxDistance
        billboard.Parent = target

        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Size = UDim2.fromScale(1, 1)
        label.Font = Enum.Font.GothamBold
        label.TextSize = 12
        label.TextColor3 = config.color
        label.TextStrokeTransparency = 0.25
        label.Text = target.Name
        label.Parent = billboard
        markers[target] = { highlight = highlight, billboard = billboard, label = label, category = category }
    end

    local function refreshMarkers()
        local character = player.Character
        local localRoot = character and rootOf(character)
        if not localRoot then return end
        local wanted = {}
        for category, isEnabled in pairs(enabled) do
            if isEnabled then
                for _, target in ipairs(targetsFor(category)) do
                    local root = rootOf(target)
                    if root then
                        local distance = (root.Position - localRoot.Position).Magnitude
                        if distance <= maxDistance then
                            wanted[target] = true
                            local entry = markers[target]
                            if not entry or entry.category ~= category or not entry.highlight.Parent then
                                removeMarker(target)
                                makeMarker(target, category, root)
                                entry = markers[target]
                            end
                            if entry then
                                entry.billboard.Adornee = root
                                entry.billboard.MaxDistance = maxDistance
                                entry.highlight.DepthMode = throughWalls
                                    and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
                                entry.label.Text = showDistance
                                    and (target.Name .. "  [" .. tostring(math.floor(distance)) .. "m]")
                                    or target.Name
                            end
                        end
                    end
                end
            end
        end
        for target in pairs(markers) do
            if not wanted[target] or not target.Parent then removeMarker(target) end
        end
    end

    for category, config in pairs(categories) do
        enabled[category] = false
        ui.toggle(left, "ESP " .. category, "Show nearby " .. string.lower(category) .. " markers.", false, function(value)
            enabled[category] = value
            setActiveFeature("ESP " .. category, value)
            if not value then
                for target, entry in pairs(markers) do
                    if entry.category == category then removeMarker(target) end
                end
            end
        end, config.icon)
    end

    ui.slider(left, "Max Distance", 100, 5000, maxDistance, function(value)
        maxDistance = value
        ctx.settings.espMaxDistance = value
        ctx.save()
    end, "scan")
    ui.toggle(right, "Show Distance", "Append target distance to each ESP label.", showDistance, function(value)
        showDistance = value
        ctx.settings.espShowDistance = value
        ctx.save()
    end, "activity")
    ui.toggle(right, "Outline Through Walls", "Draw ESP outlines even when targets are occluded.", throughWalls, function(value)
        throughWalls = value
        ctx.settings.espThroughWalls = value
        for _, entry in pairs(markers) do
            entry.highlight.DepthMode = value and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
        end
        ctx.save()
    end, "scan")
    ui.info(right, "Live sources", "Players · Workspace.ChestModels · Workspace.Enemies · _WorldOrigin.Locations · dropped Fruit Tools.", "database")
    ui.info(right, "Collectibles", "Berry and flower markers appear when their collectible folders or models exist in the current region.", "sprout")

    task.spawn(function()
        while running do
            local any = false
            for _, value in pairs(enabled) do if value then any = true break end end
            if any then
                local ok, err = pcall(refreshMarkers)
                if not ok then ctx.log("ESP refresh:", err) end
            else
                for target in pairs(markers) do removeMarker(target) end
            end
            task.wait(0.45)
        end
    end)
    ctx.onUnload(function()
        running = false
        for target in pairs(markers) do removeMarker(target) end
    end)
end

local function buildSystem(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "System", "settings")
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local Lighting = game:GetService("Lighting")
    local Workspace = game:GetService("Workspace")
    local player = Players.LocalPlayer
    local speedEnabled = false
    local speedValue = tonumber(ctx.settings.walkSpeed) or 80
    local originalSpeed = nil
    local noclipEnabled = false
    local flyEnabled = false
    local flyMode = ctx.settings.flyMode or "MoveDirection"
    local flySpeed = tonumber(ctx.settings.flySpeed) or 90
    local flyVelocity, flyGyro
    local collisionSaved = {}
    local graphicsSaved = nil
    local brightSaved = nil
    local fogSaved = nil
    local fpsCap = tonumber(ctx.settings.fpsCap) or 60

    local function humanoid()
        local char = player.Character
        return char and char:FindFirstChildOfClass("Humanoid")
    end
    local function rootPart()
        local char = player.Character
        return char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
    end
    local function applySpeed()
        local hum = humanoid()
        if not hum then return end
        if speedEnabled then
            if originalSpeed == nil then originalSpeed = hum.WalkSpeed end
            hum.WalkSpeed = speedValue
        elseif originalSpeed ~= nil then
            hum.WalkSpeed = originalSpeed
            originalSpeed = nil
        end
    end
    local function restoreCollision()
        for part, oldValue in pairs(collisionSaved) do
            if part and part.Parent then pcall(function() part.CanCollide = oldValue end) end
        end
        table.clear(collisionSaved)
    end
    local function stopFly()
        flyEnabled = false
        if flyVelocity then pcall(function() flyVelocity:Destroy() end) flyVelocity = nil end
        if flyGyro then pcall(function() flyGyro:Destroy() end) flyGyro = nil end
    end
    local function startFly()
        local root = rootPart()
        if not root then
            ctx.notify("Fly", "Character root is not available.", "Warning")
            return
        end
        stopFly()
        flyEnabled = true
        flyVelocity = Instance.new("BodyVelocity")
        flyVelocity.Name = "BE_BF_FlyVelocity"
        flyVelocity.MaxForce = Vector3.new(1000000, 1000000, 1000000)
        flyVelocity.P = 12500
        flyVelocity.Velocity = Vector3.zero
        flyVelocity.Parent = root
        flyGyro = Instance.new("BodyGyro")
        flyGyro.Name = "BE_BF_FlyGyro"
        flyGyro.MaxTorque = Vector3.new(1000000, 1000000, 1000000)
        flyGyro.P = 12000
        flyGyro.CFrame = root.CFrame
        flyGyro.Parent = root
    end
    local function setLowGraphics(value)
        if value then
            if graphicsSaved then return end
            graphicsSaved = { shadows = Lighting.GlobalShadows, effects = {} }
            Lighting.GlobalShadows = false
            for _, item in ipairs(Workspace:GetDescendants()) do
                if item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") then
                    graphicsSaved.effects[item] = item.Enabled
                    item.Enabled = false
                end
            end
        elseif graphicsSaved then
            Lighting.GlobalShadows = graphicsSaved.shadows
            for item, oldValue in pairs(graphicsSaved.effects) do
                if item and item.Parent then pcall(function() item.Enabled = oldValue end) end
            end
            graphicsSaved = nil
        end
    end
    local function setFullBright(value)
        if value then
            if brightSaved then return end
            brightSaved = {
                Brightness = Lighting.Brightness,
                ClockTime = Lighting.ClockTime,
                Ambient = Lighting.Ambient,
                OutdoorAmbient = Lighting.OutdoorAmbient,
                GlobalShadows = Lighting.GlobalShadows,
            }
            Lighting.Brightness = 3
            Lighting.ClockTime = 14
            Lighting.Ambient = Color3.new(1, 1, 1)
            Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
            Lighting.GlobalShadows = false
        elseif brightSaved then
            for key, value2 in pairs(brightSaved) do pcall(function() Lighting[key] = value2 end) end
            brightSaved = nil
        end
    end
    local function setNoFog(value)
        if value then
            if fogSaved then return end
            fogSaved = { FogStart = Lighting.FogStart, FogEnd = Lighting.FogEnd, atmospheres = {} }
            Lighting.FogStart = 0
            Lighting.FogEnd = 1000000
            for _, item in ipairs(Lighting:GetDescendants()) do
                if item:IsA("Atmosphere") then
                    fogSaved.atmospheres[item] = { Density = item.Density, Haze = item.Haze, Glare = item.Glare }
                    item.Density, item.Haze, item.Glare = 0, 0, 0
                end
            end
        elseif fogSaved then
            Lighting.FogStart, Lighting.FogEnd = fogSaved.FogStart, fogSaved.FogEnd
            for item, values in pairs(fogSaved.atmospheres) do
                if item and item.Parent then
                    pcall(function()
                        item.Density, item.Haze, item.Glare = values.Density, values.Haze, values.Glare
                    end)
                end
            end
            fogSaved = nil
        end
    end

    ui.toggle(left, "Custom Walk Speed", "Apply your selected Walk Speed to your character.", false, function(value)
        speedEnabled = value
        setActiveFeature("Custom Walk Speed", value)
        applySpeed()
    end, "gauge")
    ui.slider(left, "Walk Speed", 16, 250, speedValue, function(value)
        speedValue = value
        ctx.settings.walkSpeed = value
        ctx.save()
        if speedEnabled then applySpeed() end
    end, "move")
    ui.slider(left, "Fly Speed", 20, 250, flySpeed, function(value)
        flySpeed = value
        ctx.settings.flySpeed = value
        ctx.save()
    end, "wind")
    ui.dropdown(left, "Fly Mode", { "MoveDirection", "Camera" }, function(value)
        flyMode = value
        ctx.settings.flyMode = value
        ctx.save()
    end)
    ui.toggle(left, "Fly", "Local character flight; use movement controls and jump to rise.", false, function(value)
        if value and activeFeatureStates["Auto Deliver Gifts"] then
            ctx.notify("Fly", "Stop Auto Deliver Gifts before starting manual Fly.", "Warning")
            return
        end
        setActiveFeature("Fly", value)
        if value then startFly() else stopFly() end
    end, "wind")
    ui.toggle(left, "NoClip", "Temporarily disable collision on your character parts.", false, function(value)
        noclipEnabled = value
        setActiveFeature("NoClip", value)
        if not value then restoreCollision() end
    end, "move")

    ui.toggle(right, "Low Graphics", "Disable local particles, trails, beams and global shadows.", false, function(value)
        setActiveFeature("Low Graphics", value)
        setLowGraphics(value)
    end, "gauge")
    ui.toggle(right, "Full Bright", "Set local lighting to a bright preset; restores original values when off.", false, function(value)
        setActiveFeature("Full Bright", value)
        setFullBright(value)
    end, "sun")
    ui.toggle(right, "Remove Fog", "Remove local fog and Atmosphere haze.", false, function(value)
        setActiveFeature("Remove Fog", value)
        setNoFog(value)
    end, "cloud")
    ui.slider(right, "FPS Cap", 30, 240, fpsCap, function(value)
        fpsCap = value
        ctx.settings.fpsCap = value
        ctx.save()
        local env = (getgenv and getgenv()) or _G
        local setter = env.setfpscap or setfpscap
        if type(setter) == "function" then
            local ok, err = pcall(setter, value)
            if not ok then ctx.notify("FPS Cap", tostring(err), "Warning") end
        else
            ctx.notify("FPS Cap", "This executor does not expose setfpscap.", "Warning")
        end
    end, "activity")
    ui.info(right, "Platform note", "Fly uses the active movement controls; vertical descent is available with LeftControl on keyboard.", "info")
    ui.info(right, "Unavailable engine control", "Disable 3D Rendering is protected by RobloxScriptSecurity in this client and cannot be called by this module.", "shield")
    ui.info(right, "Pending controller mapping", "Camera shake, damage numbers, ally effects and attack-effect suppression need their current client controllers mapped before they can be safely changed.", "info")

    local steppedConnection = RunService.Stepped:Connect(function()
        if noclipEnabled then
            local char = player.Character
            if char then
                for _, item in ipairs(char:GetDescendants()) do
                    if item:IsA("BasePart") then
                        if collisionSaved[item] == nil then collisionSaved[item] = item.CanCollide end
                        item.CanCollide = false
                    end
                end
            end
        end
    end)
    local flyConnection = RunService.Heartbeat:Connect(function()
        if not flyEnabled then return end
        local root = rootPart()
        local hum = humanoid()
        local camera = Workspace.CurrentCamera
        if not root or not hum or not flyVelocity or not flyGyro then
            stopFly()
            return
        end
        local direction = hum.MoveDirection
        -- Humanoid.MoveDirection already contains the camera-relative movement vector in world space.
        -- Camera mode changes only the facing direction below; it must not invert the movement vector.
        local vertical = 0
        if hum.Jump then vertical = 1 end
        local okDown, down = pcall(function() return UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) end)
        if okDown and down then vertical = -1 end
        flyVelocity.Velocity = direction * flySpeed + Vector3.new(0, vertical * flySpeed, 0)
        if camera and flyMode == "Camera" then flyGyro.CFrame = camera.CFrame else flyGyro.CFrame = root.CFrame end
    end)
    local characterConnection = player.CharacterAdded:Connect(function()
        task.wait(0.5)
        originalSpeed = nil
        applySpeed()
        if flyEnabled then startFly() end
        if noclipEnabled then restoreCollision() end
    end)

    ctx.onUnload(function()
        speedEnabled = false
        applySpeed()
        stopFly()
        noclipEnabled = false
        restoreCollision()
        setLowGraphics(false)
        setFullBright(false)
        setNoFog(false)
        pcall(function() steppedConnection:Disconnect() end)
        pcall(function() flyConnection:Disconnect() end)
        pcall(function() characterConnection:Disconnect() end)
        local env = (getgenv and getgenv()) or _G
        local setter = env.setfpscap or setfpscap
        if type(setter) == "function" then pcall(setter, 60) end
    end)
end


-- TEST Christmas automation. Isolated from the existing farm and boss controllers.
local function buildChristmasDeliveries(ctx, page)
    local ui = ctx.ui
    local left = ui.section(page.left, "Christmas Deliveries", "package")
    local right = ui.section(page.right, "Delivery Status", "package")
    local status = ui.info(left, "Status", "Idle", "activity")
    local detail = ui.info(right, "Current step", "Waiting to start", "info")
    local houseLabel = ui.info(right, "House", "—", "home")
    local count = tonumber(ctx.settings.christmasDeliveryCount) or 1
    count = math.clamp(math.floor(count), 1, 41)
    ui.slider(left, "Deliveries", 1, 41, count, function(value)
        count = math.clamp(math.floor(value), 1, 41)
        ctx.settings.christmasDeliveryCount = count
        ctx.save()
    end, "package")

    local RunService = game:GetService("RunService")
    local CollectionService = game:GetService("CollectionService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local VirtualInputManager = game:GetService("VirtualInputManager")
    local GuiService = game:GetService("GuiService")
    local env = (getgenv and getgenv()) or _G
    local X = { state = "Idle", run = 0, log = {}, conn = nil }
    local collide = {}
    local playerScripts = player:FindFirstChild("PlayerScripts")
    local christmasLocal = playerScripts and playerScripts:FindFirstChild("ChristmasLocal")
    local travelModule = christmasLocal and christmasLocal:FindFirstChild("ChimneyTravel")
    local remoteFolder = ReplicatedStorage:FindFirstChild("Remotes")
    local remote = remoteFolder and remoteFolder:FindFirstChild("ChristmasEvent")
    local dialogueModule = ReplicatedStorage:FindFirstChild("DialogueController")
    local commands, dialogue
    local moduleOk, moduleValue = pcall(function()
        assert(travelModule, "ChristmasLocal.ChimneyTravel missing")
        return require(travelModule)
    end)
    if moduleOk and type(moduleValue) == "table" then commands = moduleValue.COMMANDS end
    local dialogueOk, dialogueValue = pcall(function()
        assert(dialogueModule, "DialogueController missing")
        return require(dialogueModule)
    end)
    if dialogueOk and type(dialogueValue) == "table" then dialogue = dialogueValue end

    local function note(message)
        table.insert(X.log, tostring(message))
        if #X.log > 12 then table.remove(X.log, 1) end
        detail.Text = tostring(message)
        status.Text = X.state
    end
    -- A delivery is successful only after a NEW candy notification appears.
    -- Existing notifications are deliberately ignored when a house attempt starts.
    local function watchCandy(data)
        local gui = player:FindFirstChild("PlayerGui")
        local stack = gui and gui:FindFirstChild("NotificationStack", true)
        local connections, hooked = {}, {}
        if not stack then
            note("Candy confirmation feed unavailable · delivery will not be counted")
            return function() end
        end
        local function inspect(object, isNew)
            if not (object:IsA("TextLabel") or object:IsA("TextButton")) or hooked[object] then return end
            hooked[object] = true
            local function check()
                if data.candyConfirmed then return end
                local textValue = string.lower(tostring(object.Text or ""))
                textValue = string.gsub(textValue, "<[^>]->", " ")
                local spanish = string.find(textValue, "obtuviste", 1, true)
                    and string.find(textValue, "caramelo", 1, true)
                local english = (string.find(textValue, "you got", 1, true)
                    or string.find(textValue, "obtained", 1, true))
                    and string.find(textValue, "candy", 1, true)
                if spanish or english then
                    data.candyConfirmed = true
                    data.candyText = textValue
                    note("Candy received · delivery confirmed")
                end
            end
            table.insert(connections, object:GetPropertyChangedSignal("Text"):Connect(check))
            if isNew then task.defer(check) end
        end
        for _, object in ipairs(stack:GetDescendants()) do inspect(object, false) end
        table.insert(connections, stack.DescendantAdded:Connect(function(object) inspect(object, true) end))
        return function()
            for _, connection in ipairs(connections) do pcall(function() connection:Disconnect() end) end
            table.clear(connections)
        end
    end
    local function parts()
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if humanoid and root and humanoid.Health > 0 then return character, humanoid, root end
    end
    local function indoors()
        local _, _, root = parts()
        return root ~= nil and root.Position.Y < -4000
    end
    local function restore()
        for part, original in pairs(collide) do
            if part and part.Parent then pcall(function() part.CanCollide = original end) end
        end
        table.clear(collide)
    end
    local function inCutscene(character)
        if not character then return false end
        if character:GetAttribute("InCutscene") == true then return true end
        local flag = character:FindFirstChild("InCutscene")
        return flag ~= nil and flag:IsA("BoolValue") and flag.Value == true
    end
    -- Same Fast Attack sender as Auto Farm: RegisterAttack + SendHitsToServer.
    -- Head validation is the same 60-stud hit range; no artificial body-size edits.
    local function sendGiftFastHit(target, playerRoot, combo)
        local executorEnv
        if type(getrenv) == "function" then
            local ok, result = pcall(getrenv)
            if ok then executorEnv = result end
        end
        executorEnv = executorEnv or _G
        local runtimeGlobals = type(executorEnv) == "table" and executorEnv._G
        local sendHits = type(runtimeGlobals) == "table" and runtimeGlobals.SendHitsToServer
        if type(sendHits) ~= "function" then return false, "SendHitsToServer unavailable" end
        local modules = ReplicatedStorage:FindFirstChild("Modules")
        local net = modules and modules:FindFirstChild("Net")
        local registerAttack = net and net:FindFirstChild("RE/RegisterAttack")
        if not registerAttack then return false, "RegisterAttack unavailable" end
        local targetHumanoid = target and target:FindFirstChildOfClass("Humanoid")
        local head = target and target:FindFirstChild("Head")
        if not targetHumanoid or targetHumanoid.Health <= 0 or not head
            or (head.Position - playerRoot.Position).Magnitude > 60 then
            return false, "Target outside 60-stud hit range"
        end
        local ok, err = pcall(function()
            registerAttack:FireServer(0.4, combo)
            sendHits(head, {})
        end)
        if not ok then return false, tostring(err) end
        return true
    end
    function X.stop()
        X.run += 1
        X.state = "Idle"
        if X.conn then pcall(function() X.conn:Disconnect() end) X.conn = nil end
        if X.candyCleanup then pcall(X.candyCleanup) X.candyCleanup = nil end
        if X.bringConn then pcall(function() X.bringConn:Disconnect() end) X.bringConn = nil end
        local _, humanoid, root = parts()
        if humanoid and root then
            pcall(function()
                humanoid:MoveTo(root.Position)
                humanoid:Move(Vector3.zero, false)
                root.AssemblyLinearVelocity = Vector3.zero
            end)
        end
        restore()
        status.Text = "Idle"
        detail.Text = "Stopped; character collision restored"
        setActiveFeature("Auto Deliver Gifts", false)
    end
    local function step(goal, speed, dt)
        local character, _, root = parts()
        if not character then return 0 end
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") then
                if collide[part] == nil then collide[part] = part.CanCollide end
                if part.CanCollide then part.CanCollide = false end
            end
        end
        local delta = goal - root.Position
        root.AssemblyLinearVelocity = Vector3.zero
        if delta.Magnitude > 0.5 then
            root.CFrame = root.CFrame.Rotation + (root.Position + delta.Unit * math.min(delta.Magnitude, speed * math.min(dt, 0.1)))
        end
        return delta.Magnitude
    end
    local function tap(gui)
        if not gui or not gui.Parent then return false end
        local point = gui.AbsolutePosition + gui.AbsoluteSize / 2 + GuiService:GetGuiInset()
        VirtualInputManager:SendMouseButtonEvent(point.X, point.Y, 0, true, game, 0)
        task.wait(0.08)
        VirtualInputManager:SendMouseButtonEvent(point.X, point.Y, 0, false, game, 0)
        return true
    end
    -- RichMan is a distinct house scene: the Butler guards the host until the
    -- Ming vase is broken. Resolve that prop before waiting for the host prompt.
    local function findRichManVase(room)
        if not room then return nil end
        local _, _, root = parts()
        local best, bestDistance
        for _, object in ipairs(room:GetDescendants()) do
            local objectName = string.lower(tostring(object.Name))
            if (objectName == "ming" or objectName == "vase" or string.find(objectName, "ming vase", 1, true))
                and (object:IsA("Model") or object:IsA("BasePart")) then
                local part = object:IsA("BasePart") and object or object:FindFirstChildWhichIsA("BasePart", true)
                if part and part:IsDescendantOf(room) then
                    local distance = root and (part.Position - root.Position).Magnitude or math.huge
                    if distance <= 120 and (not bestDistance or distance < bestDistance) then
                        best, bestDistance = object, distance
                    end
                end
            end
        end
        return best
    end
    local function objectivePromptScore(prompt, objective)
        local promptText = string.lower(tostring(prompt.ActionText) .. " " .. tostring(prompt.Name) .. " " .. tostring(prompt.ObjectText))
        local score = 0
        if string.find(promptText, "gift", 1, true) or string.find(promptText, "regalo", 1, true) then score += 8 end
        for word in string.lower(tostring(objective or "")):gmatch("[%w']+") do
            if #word >= 4 and string.find(promptText, word, 1, true) then score += 4 end
        end
        if string.find(promptText, "talk", 1, true) or string.find(promptText, "interact", 1, true)
            or string.find(promptText, "speak", 1, true) then score += 2 end
        return score
    end
    local function findObjectiveProp(room, objective, root)
        local textValue = string.lower(tostring(objective or ""))
        local destructive = false
        for _, verb in ipairs({ "break", "destroy", "smash", "crack", "shatter", "hit", "attack", "damage", "rompe", "romper", "destruye", "golpea" }) do
            if string.find(textValue, verb, 1, true) then destructive = true break end
        end
        if not destructive or not room or not root then return nil end
        local ignored = {
            ["the"]=true, ["and"]=true, ["with"]=true, ["from"]=true, ["this"]=true, ["that"]=true, ["your"]=true,
            ["break"]=true, ["destroy"]=true, ["smash"]=true, ["crack"]=true, ["shatter"]=true, ["hit"]=true,
            ["attack"]=true, ["damage"]=true, ["rompa"]=true, ["romper"]=true, ["destruye"]=true, ["golpea"]=true,
            ["butler"]=true, ["guard"]=true, ["host"]=true, ["npc"]=true, ["enemy"]=true, ["object"]=true
        }
        local words = {}
        for word in textValue:gmatch("[%w']+") do
            if #word >= 4 and not ignored[word] then table.insert(words, word) end
        end
        local best, bestScore, bestDistance
        for _, object in ipairs(room:GetDescendants()) do
            if object:IsA("Model") or object:IsA("BasePart") then
                local name = string.lower(tostring(object.Name))
                local isCharacter = object:IsA("Model") and object:FindFirstChildOfClass("Humanoid") ~= nil
                if not isCharacter and name ~= "part" and name ~= "meshpart" and name ~= "handle" then
                    local score = 0
                    for _, word in ipairs(words) do
                        if string.find(name, word, 1, true) then score += 3 end
                    end
                    if score > 0 then
                        local part = object:IsA("BasePart") and object or object:FindFirstChildWhichIsA("BasePart", true)
                        if part then
                            local distance = (part.Position - root.Position).Magnitude
                            if distance <= 120 and (not bestScore or score > bestScore or (score == bestScore and distance < bestDistance)) then
                                best, bestScore, bestDistance = object, score, distance
                            end
                        end
                    end
                end
            end
        end
        return best
    end
    local function deliverOne(mine)
        local function alive()
            return mine == X.run and parts() ~= nil
        end
        local function waitFor(seconds, check)
            local started = os.clock()
            while alive() and os.clock() - started < seconds do
                local result = check()
                if result then return result end
                task.wait(0.2)
            end
        end
        local function glide(goal, speed)
            local started = os.clock()
            while alive() and os.clock() - started < 60 do
                if step(goal, speed, RunService.Heartbeat:Wait()) < 1.5 then break end
            end
            restore()
        end
        if X.candyCleanup then pcall(X.candyCleanup) X.candyCleanup = nil end
        local data = {
            house = "?", scene = "Unknown", sceneAction = "", sceneArgs = {},
            objective = "", objectiveChangedAt = 0, sceneAnnounced = false,
            vaseDone = false, vaseLastAttack = 0, vaseRetryAt = 0, vaseNoticeAt = 0,
            ring = 1, rung = false, ringAttemptAt = 0, finished = false, candyConfirmed = false
        }
        X.last = data
        X.candyCleanup = watchCandy(data)
        if X.conn then X.conn:Disconnect() end
        X.conn = remote.OnClientEvent:Connect(function(a, ...)
            local args = { ... }
            local b, c = args[1], args[2]
            if a == commands.House then
                data.house = tostring(b)
                data.scene = tostring(b)
                data.sceneAction = tostring(c or "")
                data.sceneArgs = args
                houseLabel.Text = data.scene .. (data.sceneAction ~= "" and (" · " .. data.sceneAction) or "")
                if not data.sceneAnnounced then
                    data.sceneAnnounced = true
                    note("Detected Christmas scene · " .. data.scene)
                end
            elseif a == commands.Scene and b == "Objective" then
                data.objective = tostring(c or "")
                data.objectiveChangedAt = os.clock()
                if data.objective ~= "" then note("Objective · " .. data.objective) end
            elseif a == commands.Scene and b == "Ring" then
                data.ring, data.rung, data.ringAttemptAt = tonumber(c) or 1, false, 0
            elseif a == commands.Scene and b == "Finish" then
                data.finished = true
                note("Scene finished · waiting for candy confirmation")
            end
        end)

        if not indoors() then
            local attemptedMouths = setmetatable({}, { __mode = "k" })
            local function nearestOpenMouth()
                local _, _, root = parts()
                if not root then return nil end
                local best, bestDistance
                for _, item in ipairs(CollectionService:GetTagged("ChristmasChimneyMouth")) do
                    local mouth = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart")
                    if mouth and mouth:IsDescendantOf(workspace) and item:GetAttribute("Open") == true
                        and not attemptedMouths[mouth] then
                        local distance = (mouth.Position - root.Position).Magnitude
                        if not bestDistance or distance < bestDistance then best, bestDistance = mouth, distance end
                    end
                end
                if bestDistance and bestDistance < 800 then return best end
            end
            local mouth = nearestOpenMouth()
            if not mouth then
                X.state = "Traveling"
                note("No open chimney nearby · moving to North Pole")
                local _, _, root = parts()
                if not root then return false, "Character unavailable before North Pole travel" end
                glide(Vector3.new(root.Position.X, 250, root.Position.Z), 300)
                if not alive() then return false, "Stopped during North Pole travel" end
                glide(Vector3.new(-1042, 250, -14500), 300)
                if not alive() then return false, "Stopped during North Pole travel" end
                glide(Vector3.new(-1042, 60, -14500), 150)
                if not alive() then return false, "Stopped during North Pole travel" end
            end

            -- A chimney can report Open=true without successfully assigning a house.
            -- Try another open mouth; if every current mouth failed, clear the attempt
            -- set after a short cycle and scan again. Only Stop cancels this loop.
            local lastNotice, lastReset = 0, os.clock()
            while alive() and not indoors() do
                mouth = nearestOpenMouth()
                if not mouth then
                    if os.clock() - lastReset >= 12 then
                        table.clear(attemptedMouths)
                        lastReset = os.clock()
                    end
                    X.state = "Waiting"
                    if os.clock() - lastNotice >= 15 then
                        note("No usable house yet · scanning other chimneys")
                        lastNotice = os.clock()
                    end
                    task.wait(2)
                else
                    attemptedMouths[mouth] = true
                    X.state = "Traveling"
                    note("Trying another open chimney")
                    local _, _, root = parts()
                    if not root then return false, "Character unavailable while entering chimney" end
                    local base = mouth.Position - Vector3.new(0, mouth.Size.Y / 2, 0)
                    local top = math.max(base.Y + 25, root.Position.Y)
                    glide(Vector3.new(root.Position.X, top, root.Position.Z), 120)
                    glide(Vector3.new(base.X, base.Y + 20, base.Z), 120)
                    glide(base + Vector3.new(0, 18, 0), 80)
                    if waitFor(8, indoors) then
                        note("House entered · continuing delivery")
                        task.wait(2)
                        break
                    end
                    restore()
                    note("Chimney did not create a house · switching chimney")
                    task.wait(0.5)
                end
            end
            if not alive() then return false, "Stopped while searching for a usable chimney" end
        end

        local started, idle, lastHit, warned = os.clock(), os.clock(), 0, false
        while alive() and os.clock() - started < 240 do
            if not indoors() then
                if data.candyConfirmed then
                    if X.candyCleanup then pcall(X.candyCleanup) X.candyCleanup = nil end
                    return true, "House " .. data.house .. " delivered candy and exited"
                end
                task.wait(1)
                if not alive() then return false, "Stopped after leaving house" end
                note("Exited without candy · delivery NOT counted")
                if X.candyCleanup then pcall(X.candyCleanup) X.candyCleanup = nil end
                return false, "House " .. data.house .. " exited without candy confirmation"
            end
            local character, humanoid, root = parts()
            local room = workspace:FindFirstChild("Map")
            room = room and room:FindFirstChild("ChristmasChimneyRooms")
            local prompt, promptDistance, promptScore = nil, math.huge, -1
            for _, candidate in ipairs(room and room:GetDescendants() or {}) do
                if candidate:IsA("ProximityPrompt") and candidate.Enabled then
                    local host = candidate.Parent
                    local pos = host and (host:IsA("BasePart") and host.Position or host:IsA("Model") and host:GetPivot().Position)
                    local distance = pos and (pos - root.Position).Magnitude or math.huge
                    local score = objectivePromptScore(candidate, data.objective)
                    if distance <= 35 and (score > promptScore or (score == promptScore and distance < promptDistance)) then
                        prompt, promptDistance, promptScore = candidate, distance, score
                    end
                end
            end
            local enemyFolder = workspace:FindFirstChild("Enemies")
            local enemy
            for _, model in ipairs(enemyFolder and enemyFolder:GetChildren() or {}) do
                local enemyHumanoid = model:FindFirstChildOfClass("Humanoid")
                local enemyRoot = model:FindFirstChild("HumanoidRootPart")
                if enemyHumanoid and enemyRoot and enemyHumanoid.Health > 0
                    and (enemyRoot.Position - root.Position).Magnitude < 200 then
                    enemy = model
                    break
                end
            end
            local sceneTarget
            if not data.vaseDone and os.clock() >= (data.vaseRetryAt or 0) then
                if data.scene == "RichMan" then
                    sceneTarget = findRichManVase(room)
                end
                if not sceneTarget then
                    sceneTarget = findObjectiveProp(room, data.objective, root)
                end
            end
            local rings = workspace:FindFirstChild("ChristmasTalkRings")
            local hint = rings and rings:FindFirstChild("TalkHint")
            local activeDialogue = dialogue and dialogue.getActiveDialogue and dialogue.getActiveDialogue()
            if sceneTarget then
                X.state = "Scene task"
                local vasePart = sceneTarget:IsA("BasePart") and sceneTarget or sceneTarget:FindFirstChildWhichIsA("BasePart", true)
                if vasePart then
                    local distance = (vasePart.Position - root.Position).Magnitude
                    if distance > 8 then
                        humanoid:MoveTo(vasePart.Position)
                        note("RichMan · approaching the Ming vase to distract the Butler")
                    elseif os.clock() - (data.vaseLastAttack or 0) >= 0.35 then
                        data.vaseLastAttack = os.clock()
                        local backpack = player:FindFirstChildOfClass("Backpack")
                        local tool
                        for _, container in ipairs({ character, backpack }) do
                            if container then
                                for _, item in ipairs(container:GetChildren()) do
                                    if item:IsA("Tool") and (item.ToolTip == "Melee" or item.ToolTip == "Sword") then
                                        tool = item
                                        break
                                    end
                                end
                            end
                            if tool then break end
                        end
                        if tool then
                            if tool.Parent ~= character then humanoid:EquipTool(tool) task.wait(0.12) end
                            local controllers = ReplicatedStorage:FindFirstChild("Controllers")
                            local combatModule = controllers and controllers:FindFirstChild("CombatController")
                            local combatOk, combat = pcall(function() return require(combatModule) end)
                            local attacked = false
                            if combatOk and type(combat) == "table" and type(combat.Attack) == "function" then
                                attacked = pcall(function() combat:Attack(tool) end)
                            end
                            if not attacked then pcall(function() tool:Activate() end) end
                            if os.clock() - (data.vaseNoticeAt or 0) > 2 then
                                note("RichMan · attacking the Ming vase; waiting for Butler to leave the host")
                                data.vaseNoticeAt = os.clock()
                            end
                        else
                            note("RichMan · no Melee/Sword tool available to break the vase")
                            data.vaseRetryAt = os.clock() + 2
                        end
                    end
                    if not sceneTarget.Parent then
                        data.vaseDone = true
                        note("RichMan · vase cleared; resuming host interaction")
                    elseif os.clock() - (data.vaseLastAttack or 0) > 8 then
                        data.vaseRetryAt = os.clock() + 1.5
                    end
                else
                    data.vaseDone = true
                end
                task.wait(0.25)
                idle = os.clock()
            elseif enemy then
                X.state = "Farming"
                local enemyHumanoid = enemy:FindFirstChildOfClass("Humanoid")
                local enemyRoot = enemy:FindFirstChild("HumanoidRootPart")
                note("Combat inside house · " .. enemy.Name)
                local backpack = player:FindFirstChildOfClass("Backpack")
                local tool
                for _, container in ipairs({ character, backpack }) do
                    if container then
                        for _, item in ipairs(container:GetChildren()) do
                            if item:IsA("Tool") and (item.ToolTip == "Melee" or item.ToolTip == "Sword") then
                                tool = item
                                break
                            end
                        end
                    end
                    if tool then break end
                end
                if not tool then return false, "No Melee/Sword tool available for native combat" end
                if tool.Parent ~= character then humanoid:EquipTool(tool) task.wait(0.15) end
                local controllers = ReplicatedStorage:FindFirstChild("Controllers")
                local combatModule = controllers and controllers:FindFirstChild("CombatController")
                local combatOk, combat = pcall(function() return require(combatModule) end)
                if not combatOk or type(combat) ~= "table" or type(combat.Attack) ~= "function" then
                    return false, "Native CombatController:Attack unavailable"
                end
                local remotes = ReplicatedStorage:FindFirstChild("Remotes")
                local comm = remotes and remotes:FindFirstChild("CommF_")
                if not character:FindFirstChild("HasBuso") and comm then
                    task.spawn(function() pcall(function() comm:InvokeServer("Buso") end) end)
                end
                local function houseTargets()
                    local result = {}
                    local folder = workspace:FindFirstChild("Enemies")
                    local _, _, currentRoot = parts()
                    if not folder or not currentRoot then return result end
                    for _, model in ipairs(folder:GetChildren()) do
                        local hum = model:FindFirstChildOfClass("Humanoid")
                        local modelRoot = model:FindFirstChild("HumanoidRootPart")
                        if hum and hum.Health > 0 and modelRoot
                            and (modelRoot.Position - currentRoot.Position).Magnitude <= 200 then
                            table.insert(result, model)
                        end
                    end
                    return result
                end
                local originalMobState = setmetatable({}, { __mode = "k" })
                local function stopBring()
                    if X.bringConn then pcall(function() X.bringConn:Disconnect() end) X.bringConn = nil end
                    for part, saved in pairs(originalMobState) do
                        if part and part.Parent then
                            pcall(function()
                                part.CanCollide = saved.canCollide
                                local mobHumanoid = saved.humanoid
                                if mobHumanoid and mobHumanoid.Parent then
                                    mobHumanoid.WalkSpeed = saved.walkSpeed
                                    mobHumanoid.JumpPower = saved.jumpPower
                                end
                            end)
                        end
                    end
                    table.clear(originalMobState)
                end
                local ownerCheck = isnetworkowner
                if type(ownerCheck) == "function" then
                    X.bringConn = RunService.Heartbeat:Connect(function()
                        if not alive() or not indoors() then return end
                        local targets = houseTargets()
                        local anchorModel = targets[1]
                        local anchorRoot = anchorModel and anchorModel:FindFirstChild("HumanoidRootPart")
                        if not anchorRoot then return end
                        local anchor = anchorRoot.Position
                        for _, model in ipairs(targets) do
                            local mobRoot = model:FindFirstChild("HumanoidRootPart")
                            local mobHumanoid = model:FindFirstChildOfClass("Humanoid")
                            if mobRoot and mobHumanoid then
                                local near = (mobRoot.Position - anchor).Magnitude <= 300
                                if near then
                                    local okOwner, owns = pcall(ownerCheck, mobRoot)
                                    if okOwner and owns then
                                        if not originalMobState[mobRoot] then
                                            originalMobState[mobRoot] = {
                                                canCollide = mobRoot.CanCollide,
                                                humanoid = mobHumanoid,
                                                walkSpeed = mobHumanoid.WalkSpeed,
                                                jumpPower = mobHumanoid.JumpPower,
                                            }
                                        end
                                        pcall(function()
                                            mobRoot.CFrame = CFrame.new(anchor)
                                            mobRoot.AssemblyLinearVelocity = Vector3.zero
                                            mobRoot.AssemblyAngularVelocity = Vector3.zero
                                            mobRoot.CanCollide = false
                                            mobHumanoid.WalkSpeed = 0
                                            mobHumanoid.JumpPower = 0
                                        end)
                                    end
                                end
                            end
                        end
                    end)
                else
                    note("Bring Mob unavailable · isnetworkowner missing")
                end
                local fightStarted, lastDamageAt = os.clock(), os.clock()
                local combo, targetIndex, lastHealthSum = 0, 0, nil
                local lastNoDamageNotice = 0
                while alive() and indoors() and os.clock() - fightStarted < 60 do
                    local currentCharacter, currentHumanoid, currentRoot = parts()
                    if not currentCharacter then break end
                    if inCutscene(currentCharacter) then
                        X.state = "Waiting"
                        note("Waiting for InCutscene to finish before attacking")
                        repeat task.wait(0.25) until not alive() or not indoors()
                            or not inCutscene(player.Character)
                        if not alive() or not indoors() then break end
                        X.state = "Farming"
                    end
                    if currentHumanoid.Health < currentHumanoid.MaxHealth * 0.3 then
                        X.state = "Waiting"
                        note("Low health · retreating to heal")
                        local safe = currentRoot.Position + Vector3.new(0, 80, 0)
                        while alive() and indoors() and currentHumanoid.Health < currentHumanoid.MaxHealth * 0.7 do
                            step(safe, 150, RunService.Heartbeat:Wait())
                        end
                        restore()
                        note("Health recovered · returning to enemy")
                        X.state, fightStarted, started = "Farming", os.clock(), os.clock()
                    end
                    local targets = houseTargets()
                    if #targets == 0 then break end
                    local healthSum = 0
                    for _, model in ipairs(targets) do
                        local mobHumanoid = model:FindFirstChildOfClass("Humanoid")
                        if mobHumanoid then healthSum += mobHumanoid.Health end
                    end
                    if lastHealthSum and healthSum < lastHealthSum then
                        lastDamageAt = os.clock()
                        note("Damage confirmed · nearby NPC HP " .. tostring(math.floor(healthSum)))
                    end
                    lastHealthSum = healthSum
                    local inRange = {}
                    for _, candidate in ipairs(targets) do
                        local candidateHead = candidate:FindFirstChild("Head")
                        if candidateHead and (candidateHead.Position - currentRoot.Position).Magnitude <= 60 then
                            table.insert(inRange, candidate)
                        end
                    end
                    if #inRange == 0 then
                        targetIndex = (targetIndex % #targets) + 1
                    else
                        targetIndex = (targetIndex % #inRange) + 1
                    end
                    local target = #inRange > 0 and inRange[targetIndex] or targets[targetIndex]
                    local targetRoot = target and target:FindFirstChild("HumanoidRootPart")
                    if targetRoot then
                        step(targetRoot.Position + Vector3.new(0, 7, 0), 100, RunService.Heartbeat:Wait())
                    else
                        task.wait(0.1)
                    end
                    if os.clock() - lastHit >= 0.35 then
                        lastHit = os.clock()
                        combo = combo % 4 + 1
                        local sent, sendError = sendGiftFastHit(target, currentRoot, combo)
                        if not sent and targetRoot
                            and (targetRoot.Position - currentRoot.Position).Magnitude <= 14 then
                            -- Same native fallback used by Auto Farm when hit-sender is unavailable.
                            local attackOk, attackError = pcall(function() combat:Attack(tool) end)
                            if attackOk then sent = true else sendError = tostring(attackError) end
                        end
                        if not sent and os.clock() - lastNoDamageNotice > 3 then
                            note("Fast Attack unavailable · " .. tostring(sendError))
                            lastNoDamageNotice = os.clock()
                        end
                    end
                    if os.clock() - lastDamageAt > 4 and os.clock() - lastNoDamageNotice > 3 then
                        note("Fast Attack active · waiting for server damage confirmation")
                        lastNoDamageNotice = os.clock()
                    end
                end
                stopBring()
                restore()
                idle = os.clock()
            elseif activeDialogue then
                X.state = "Waiting"
                local gui = player.PlayerGui:FindFirstChild("DialogueGui")
                local window = gui and gui:FindFirstChild("DialogueWindow")
                local options = gui and gui:FindFirstChild("OptionsList", true)
                local scroller = options and options:FindFirstChild("Scroller")
                local buttons = {}
                for _, option in ipairs(scroller and scroller:GetChildren() or {}) do
                    local button = option:FindFirstChild("Button")
                    if button and option.Visible then table.insert(buttons, button) end
                end
                if #buttons == 1 then
                    tap(buttons[1])
                    note("Dialogue action · " .. tostring(buttons[1].Text))
                elseif #buttons > 1 then
                    local best, bestScore
                    for _, button in ipairs(buttons) do
                        local textValue = string.lower(tostring(button.Text or ""))
                        for _, child in ipairs(button:GetDescendants()) do
                            if child:IsA("TextLabel") then textValue = textValue .. " " .. string.lower(child.Text) end
                        end
                        local score = 0
                        for _, word in ipairs({ "gift", "deliver", "yes", "accept", "continue", "help", "give", "regalo", "entregar", "si", "ayudar" }) do
                            if string.find(textValue, word, 1, true) then score += 2 end
                        end
                        for _, word in ipairs({ "no", "cancel", "leave", "later", "decline", "salir", "despues" }) do
                            if string.find(textValue, word, 1, true) then score -= 4 end
                        end
                        if score > 0 and (not bestScore or score > bestScore) then best, bestScore = button, score end
                    end
                    if best then
                        tap(best)
                        note("Selected delivery dialogue option · " .. tostring(best.Text))
                        warned = false
                    elseif not warned then
                        warned = true
                        local choices = {}
                        for _, button in ipairs(buttons) do table.insert(choices, tostring(button.Text)) end
                        note("Unrecognized dialogue choices · " .. table.concat(choices, " / "))
                    end
                elseif window then
                    tap(window)
                end
                task.wait(1)
                idle = os.clock()
            elseif prompt then
                X.state = "Waiting"
                local host = prompt.Parent
                local pos = host and (host:IsA("BasePart") and host.Position or host:IsA("Model") and host:GetPivot().Position)
                if pos then humanoid:MoveTo(pos) end
                waitFor(5, function() return pos and (root.Position - pos).Magnitude <= prompt.MaxActivationDistance end)
                note("House " .. data.house .. " · " .. tostring(prompt.ActionText))
                local fire = fireproximityprompt
                if type(fire) ~= "function" then return false, "fireproximityprompt unavailable" end
                fire(prompt)
                task.wait(2)
                idle = os.clock()
            elseif hint and (not data.rung or os.clock() - (data.ringAttemptAt or 0) > 5) then
                X.state = "Waiting"
                humanoid:MoveTo(Vector3.new(hint.Position.X, root.Position.Y, hint.Position.Z))
                task.wait(1)
                data.rung = true
                data.ringAttemptAt = os.clock()
                note("House " .. data.house .. " · Ring " .. tostring(data.ring) .. " · sending/retrying")
                remote:FireServer(commands.Ring, data.ring)
                task.wait(1)
                idle = os.clock()
            elseif data.candyConfirmed and os.clock() - idle > 2 then
                local exit = room and room:FindFirstChild("ExitZone", true)
                if exit and exit:IsA("BasePart") then
                    X.state = "Traveling"
                    note("Candy confirmed · leaving house")
                    humanoid:MoveTo(Vector3.new(exit.Position.X, root.Position.Y, exit.Position.Z))
                    waitFor(8, function() return not indoors() end)
                else
                    return false, "Candy confirmed but ExitZone not found"
                end
                idle = os.clock()
            elseif data.finished and not data.candyConfirmed then
                if os.clock() - idle > 10 and os.clock() - lastHit > 10 then
                    note("Scene finished · waiting for candy notification; staying inside")
                    idle = os.clock()
                end
                task.wait(0.5)
            elseif os.clock() - idle > 45 then
                note("No candy confirmation yet · continuing house objectives")
                idle = os.clock()
            else
                task.wait(0.35)
            end
        end
        return false, "House " .. data.house .. " timed out or was interrupted"
    end

    local function start(total)
        X.stop()
        local mine = X.run
        setActiveFeature("Auto Deliver Gifts", true)
        if not (remote and commands and dialogue) then
            X.state = "Error"
            note("Christmas game modules/remotes are unavailable")
            setActiveFeature("Auto Deliver Gifts", false)
            return
        end
        task.spawn(function()
            local done = 0
            while mine == X.run and done < total and player:GetAttribute("ChristmasDeliveriesAvailable") do
                local ok, success, message = pcall(deliverOne, mine)
                restore()
                if mine ~= X.run then return end
                if not ok then
                    X.state = "Error"
                    if X.conn then pcall(function() X.conn:Disconnect() end) X.conn = nil end
                    restore()
                    note("Error: " .. tostring(success))
                    setActiveFeature("Auto Deliver Gifts", false)
                    return
                end
                note((success and "Completed: " or "Attempt incomplete: ") .. tostring(message))
                if not success then
                    if X.candyCleanup then pcall(X.candyCleanup) X.candyCleanup = nil end
                    if mine ~= X.run then return end
                    X.state = "Retrying"
                    note("Delivery not counted · retrying the active house/chimney")
                    task.wait(3)
                else
                    done += 1
                    task.wait(3)
                end
            end
            if mine == X.run then
                X.state = "Completed"
                if X.conn then pcall(function() X.conn:Disconnect() end) X.conn = nil end
                restore()
                note("Deliveries completed: " .. tostring(done))
                setActiveFeature("Auto Deliver Gifts", false)
            end
        end)
    end

    ui.toggle(left, "Auto Deliver Gifts", "Automates supported Christmas chimney scenes. Unrecognized multi-choice dialogue pauses for manual input.", false, function(value)
        if value then
            local blocked = { "Auto Farm", "Auto Boss", "Chest Farm", "Fly", "Teleport", "Auto Teleport", "Travel" }
            for _, name in ipairs(blocked) do
                if activeFeatureStates[name] then
                    ctx.notify("Auto Deliver Gifts", "Stop " .. name .. " before starting gift delivery.", "Warning")
                    return
                end
            end
            local character = player.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            if root and (root:FindFirstChild("BE_BF_FlyVelocity") or root:FindFirstChild("BE_BF_AutoFarmVelocity")
                or root:FindFirstChild("BE_BF_BossVelocity")) then
                ctx.notify("Auto Deliver Gifts", "Another movement controller is active. Stop it first.", "Warning")
                return
            end
            setActiveFeature("Auto Deliver Gifts", true)
            X.state = "Starting"
            status.Text = X.state
            start(count)
        else
            X.stop()
        end
    end, "package")
    ctx.onUnload(function() X.stop() end)
end

local function buildPendingSection(ctx, page, sectionName, iconName)
    local ui = ctx.ui
    local left = ui.section(page.left, sectionName, iconName or "clock")
    ui.info(left, "Status", "Pending", "clock")
    ui.info(left, "Availability", "This section will be enabled when its feature is implemented and tested.", "info")
end

local definition = {
    Id = "blox-fruits",
    Name = "Blox Fruits",
    Version = "0.1.0-test",
    Api = 1,
    Tier = "premium",
    GameIds = { 994732206 },
    PlaceIds = { 2753915549, 4442272183, 7449423635, 85211729168715, 113741252407134, 114279672983750, 79091703265657, 100117331123089 },
    Icon = "compass",
    Defaults = { christmasDeliveryCount = 1, showMastery = true, farmWeapon = "Melee", farmGoal = "Level + Beli", farmTravelSpeed = 800, farmAttackRange = 14, farmFastAttack = true, farmBringMob = true, farmAutoQuest = true, farmAerial = true, farmHoverHeight = 25, espMaxDistance = 2500, espShowDistance = true, espThroughWalls = false, walkSpeed = 80, flySpeed = 90, flyMode = "MoveDirection", fpsCap = 60 },
    Tabs = {
        { Name = "Blox Fruits / Dashboard", Icon = "compass", Build = buildHome },
        { Name = "Blox Fruits / Player - ESP", Icon = "eye", Build = buildVisuals },
        { Name = "Blox Fruits / Player - Movement", Icon = "user", Build = buildSystem },
        { Name = "Blox Fruits / Farm", Icon = "tractor", Build = function(ctx, page)
            buildFarmRoute(ctx, page)
            buildBossFarm(ctx, page)
            buildChristmasDeliveries(ctx, page)
        end },
        { Name = "Blox Fruits / Quest Planner", Icon = "compass", Build = buildQuestPlanner },
        { Name = "Blox Fruits / Materials & Mastery", Icon = "gem", Build = buildInventory },
        { Name = "Blox Fruits / Sea Events", Icon = "wifi", Build = function(ctx, page) buildPendingSection(ctx, page, "Sea Events", "wifi") end },
        { Name = "Blox Fruits / Dragon & Dojo", Icon = "flame", Build = function(ctx, page) buildPendingSection(ctx, page, "Dragon & Dojo", "flame") end },
        { Name = "Blox Fruits / Dungeons & Trials", Icon = "castle", Build = function(ctx, page) buildPendingSection(ctx, page, "Dungeons & Trials", "swords") end },
        { Name = "Blox Fruits / Travel", Icon = "rocket", Build = function(ctx, page) buildPendingSection(ctx, page, "Travel", "compass") end },
        { Name = "Blox Fruits / Shop & Crafting", Icon = "cart", Build = function(ctx, page) buildPendingSection(ctx, page, "Shop & Crafting", "cart") end },
        { Name = "Blox Fruits / Misc & Webhook", Icon = "terminal", Build = function(ctx, page) buildPendingSection(ctx, page, "Misc & Webhook", "terminal") end },
        { Name = "Blox Fruits / Build Planner", Icon = "activity", Build = buildBuildPlanner },
        { Name = "Blox Fruits / Progression", Icon = "trophy", Build = buildProgression },
        { Name = "Blox Fruits / Settings", Icon = "settings", Build = buildSettings },
    },
}

local env = (getgenv and getgenv()) or _G
local Core = env.BrawlEmpire
if type(Core) ~= "table" or type(Core.Modules) ~= "table" or type(Core.Modules.register) ~= "function" then
    warn("[Brawl Empire BF] Core API unavailable.")
    return false, "Core API unavailable"
end
local ok, result = Core.Modules.register(definition)
if not ok then
    warn("[Brawl Empire BF] Registration failed: " .. tostring(result))
    return false, result
end
if Core.Modules.booted then
    local loaded, reason = Core.Modules.load(definition.Id)
    if not loaded then return false, reason end
end
return true
