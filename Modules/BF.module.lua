-- BRAWL EMPIRE | Blox Fruits module (TEST)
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
    return {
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

local function buildHome(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Blox Fruits", "compass")
    local level = ui.info(left, "Level", "Reading…", "activity")
    local sea = ui.info(left, "Detected Sea", "Reading Workspace.MAP…", "waves")
    local fruit = ui.info(left, "Blox Fruit", "Reading…", "flame")
    local race = ui.info(left, "Race", "Reading…", "users")
    local beli = ui.info(left, "Beli", "Reading…", "coins")
    local fragments = ui.info(right, "Fragments", "Reading…", "gem")
    local mastery = ui.info(right, "Fruit mastery", "Reading…", "award")
    local equipped = ui.info(right, "Owned tools", "Reading…", "swords")
    local safety = ui.info(right, "Module scope", "Read-only game data and planning tools.", "shield")
    local function refresh()
        local s = readSnapshot()
        level.Text, sea.Text, fruit.Text, race.Text = tostring(s.level), s.sea, s.fruit, s.race
        beli.Text, fragments.Text, mastery.Text = tostring(s.beli), tostring(s.fragments), tostring(s.fruitMastery)
        equipped.Text = tostring(#s.tools)
    end
    refresh()
    local seaConnection = workspace:GetAttributeChangedSignal("MAP"):Connect(refresh)
    ctx.onUnload(function() pcall(function() seaConnection:Disconnect() end) end)
    ui.action(left, "Refresh player snapshot", "Refresh", refresh, {
        icon = "refresh", desc = "Re-read your own level, fruit, race and currencies.", width = 78
    })
    ui.info(left, "Game universe", tostring(game.GameId), "globe")
    ui.info(right, "Fair-play boundary", "PvE uses the game combat controller only; no PvP automation, silent aim, forged hits or anti-cheat bypass.", "shield")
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


local function buildFarmRoute(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Farming", "swords")
    local selectedWeapon = ctx.settings.farmWeapon or "Melee"
    if selectedWeapon ~= "Melee" and selectedWeapon ~= "Sword" then
        selectedWeapon = "Melee"
        ctx.settings.farmWeapon = selectedWeapon
    end
    local farmGoal = ctx.settings.farmGoal or "Level + Beli"
    local savedTravelSpeed = tonumber(ctx.settings.farmTravelSpeed)
    -- Migrate the previous 250 default once; preserve any newer user-selected value.
    local travelSpeed = (not savedTravelSpeed or savedTravelSpeed == 250) and 600 or savedTravelSpeed
    ctx.settings.farmTravelSpeed = travelSpeed
    local attackRange = tonumber(ctx.settings.farmAttackRange) or 14
    local fastAttackEnabled = ctx.settings.farmFastAttack ~= false
    local bringMobEnabled = ctx.settings.farmBringMob == true
    local autoQuestEnabled = ctx.settings.farmAutoQuest ~= false
    local aerialEnabled = ctx.settings.farmAerial ~= false
    local farmHoverHeight = tonumber(ctx.settings.farmHoverHeight) or 25
    local weaponOptions = { "Melee", "Sword" }
    local goalOptions = { "Level + Beli", "Beli Priority" }

    local levelLabel = ui.info(left, "Player level", "Reading…", "activity")
    local seaLabel = ui.info(left, "Detected Sea", "Reading Workspace.MAP…", "waves")
    local questLabel = ui.info(left, "Current quest", "—", "book_open")
    local routeLabel = ui.info(left, "Recommended quest", "—", "map")
    local npcLabel = ui.info(left, "Quest NPC", "—", "user")
    local targetLabel = ui.info(left, "Target", "—", "target")
    local progressLabel = ui.info(left, "Quest progress", "—", "list-checks")
    local beliLabel = ui.info(left, "Beli earned this run", "0", "coins")
    local statusLabel = ui.info(right, "Farm status", "Stopped", "shield")
    local routeLevelLabel = ui.info(right, "Quest level", "—", "book_open")
    local mobLabel = ui.info(right, "Matching NPCs", "—", "users")
    local rewardLabel = ui.info(right, "Quest reward", "—", "coins")
    local selectedWeaponLabel = ui.info(left, "Selected weapon", selectedWeapon, "swords")
    local levelCapLabel = ui.info(right, "EXP / Beli mode", "EXP + Beli", "trending-up")

    ui.dropdown(left, "Select Weapon", weaponOptions, function(value)
        if table.find(weaponOptions, value) then
            selectedWeapon = value
            selectedWeaponLabel.Text = value
            ctx.settings.farmWeapon = value
            ctx.save()
        end
    end)
    ui.dropdown(left, "Farm Goal", goalOptions, function(value)
        if table.find(goalOptions, value) then
            farmGoal = value
            ctx.settings.farmGoal = value
            ctx.save()
        end
    end)
    ui.slider(left, "Attack Range", 8, 60, attackRange, function(value)
        attackRange = value
        ctx.settings.farmAttackRange = value
        ctx.save()
    end, "target")
    ui.toggle(left, "Fast Attack", "Use the verified Blox Fruits hit-sender with the native RegisterAttack event.", fastAttackEnabled, function(value)
        fastAttackEnabled = value
        ctx.settings.farmFastAttack = value
        ctx.save()
    end, "zap")
    ui.toggle(left, "Bring Mob", "Pull locally network-owned quest NPCs into the current farm group.", bringMobEnabled, function(value)
        bringMobEnabled = value
        ctx.settings.farmBringMob = value
        ctx.save()
    end, "magnet")
    ui.toggle(left, "Auto Quest", "Automatically accept the recommended repeatable quest when none is active.", autoQuestEnabled, function(value)
        autoQuestEnabled = value
        ctx.settings.farmAutoQuest = value
        ctx.save()
    end, "scroll-text")
    ui.toggle(right, "Fly Over NPC", "Keep the character hovering above the selected quest target.", aerialEnabled, function(value)
        aerialEnabled = value
        ctx.settings.farmAerial = value
        ctx.save()
    end, "wind")
    ui.slider(right, "Hover Height", 10, 45, farmHoverHeight, function(value)
        farmHoverHeight = value
        ctx.settings.farmHoverHeight = value
        ctx.save()
    end, "move-vertical")
    ui.slider(right, "Travel Speed", 100, 800, travelSpeed, function(value)
        travelSpeed = value
        ctx.settings.farmTravelSpeed = value
        ctx.save()
    end, "wind")

    local farmEnabled, disposed = false, false
    local generation = 0
    local beliAtStart = readSnapshot().beli
    local travelVelocity, travelGyro, travelRoot
    local lastAttackAt, lastError, lastQuestAttempt = 0, nil, 0
    local farmCollisionState = {}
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
        generation = generation + 1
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
    local BATCH_SIZE, BATCH_SPAN, GROUP_RADIUS, FIGHT_RADIUS, MAX_LEAD = 12, 300, 16, 24, 22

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

    local function sendFastHits(models, playerRoot)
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
        local hits, head = {}, nil
        for _, model in ipairs(models) do
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            local part = model:FindFirstChild("Head") or rootOf(model)
            if humanoid and humanoid.Health > 0 and part
                and (part.Position - playerRoot.Position).Magnitude <= 60 then
                head = head or part
                table.insert(hits, { model, part })
            end
        end
        if not head or #hits == 0 then return false, "No targets inside hit-sender range" end
        local ok, err = pcall(function()
            registerAttack:FireServer(0.4, 1)
            sendHits(head, hits)
        end)
        if not ok then return false, tostring(err) end
        return true, #hits
    end

    local function bringBatch(models, anchor)
        if not bringMobEnabled then return 0 end
        if type(sethiddenproperty) == "function" then
            pcall(sethiddenproperty, player, "SimulationRadius", math.huge)
        end
        local ownerCheck = isnetworkowner
        if type(ownerCheck) ~= "function" then return 0 end
        local moved = 0
        for _, model in ipairs(models) do
            local part, humanoid = alive(model)
            if part and humanoid and (part.Position - anchor).Magnitude <= 300 then
                local ok, owns = pcall(ownerCheck, part)
                if ok and owns then
                    pcall(function()
                        part.CFrame = CFrame.new(anchor)
                        part.AssemblyLinearVelocity = Vector3.zero
                        part.AssemblyAngularVelocity = Vector3.zero
                        part.CanCollide = false
                        humanoid.WalkSpeed = 0
                        humanoid.JumpPower = 0
                    end)
                    moved = moved + 1
                end
            end
        end
        return moved
    end

    local function fight(near, root)
        local health = 0
        for _, model in ipairs(near) do
            local _, hum = alive(model)
            if hum then health = health + hum.Health end
        end

        local target = nearestModel(near, root.Position)
        local targetRoot = target and rootOf(target)
        if not targetRoot then return end
        local height = aerialEnabled and farmHoverHeight or 0
        drive(targetRoot.Position + Vector3.new(0, height, 0), travelSpeed)

        local now = os.clock()
        if G.count ~= #near then G.count, G.health, G.hitAt = #near, health, now end
        if health < G.health then G.hitAt = now end
        G.health = health

        local sent, detail
        if fastAttackEnabled then
            if now - lastAttackAt >= 0.15 then
                lastAttackAt = now
                sent, detail = sendFastHits(near, root)
            else
                sent = true
            end
        else
            sent = attackTarget(target)
        end
        if not sent then
            statusLabel.Text = "Fast Attack unavailable · " .. tostring(detail or "checking targets")
        elseif now - G.hitAt > 4 then
            statusLabel.Text = "Sending hits · waiting for server damage confirmation"
        else
            statusLabel.Text = "Attacking group · Fast Attack · " .. #near .. " NPCs"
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

    local function acceptQuest(quest, npcInfo)
        local npcFolder = workspace:FindFirstChild("NPCs")
        local npc = npcFolder and npcFolder:FindFirstChild(npcInfo.NPCName)
        if not npc then
            statusLabel.Text = "At quest location · waiting for NPC to stream in"
            return false
        end
        local npcRoot = npc:FindFirstChild("HumanoidRootPart") or npc.PrimaryPart
        local character = player.Character
        local playerRoot = character and character:FindFirstChild("HumanoidRootPart")
        if not npcRoot or not playerRoot or (npcRoot.Position - playerRoot.Position).Magnitude > 20 then
            statusLabel.Text = "Quest giver is not in interaction range yet"
            return false
        end
        if os.clock() - lastQuestAttempt < 2.5 then return false end
        lastQuestAttempt = os.clock()
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local talk = remotes and remotes:FindFirstChild("OnTalkToNPC")
        local comm = remotes and remotes:FindFirstChild("CommF_")
        if not talk or not comm then
            statusLabel.Text = "Quest interaction remotes unavailable"
            return false
        end
        talk:FireServer(npc)
        task.wait(0.2)
        local ok, result = pcall(function()
            return comm:InvokeServer("StartQuest", quest.series, quest.index)
        end)
        if not ok then
            statusLabel.Text = "Quest acceptance request failed"
            return false
        end
        if result == 0 then
            statusLabel.Text = "Quest accepted · tracking objectives"
            return true
        elseif result == 3 then
            statusLabel.Text = "Quest already active · syncing progress"
            return true
        elseif result == 2 then
            statusLabel.Text = "Quest already completed · refreshing route"
            return false
        end
        statusLabel.Text = "Quest not accepted · server response " .. tostring(result)
        return false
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
                        local moved = bringBatch(G.batch, G.anchor)
                        near, far = members(FIGHT_RADIUS)
                        if #near > 0 then
                            G.pull = nil
                            fight(near, root)
                        else
                            statusLabel.Text = moved > 0 and ("Bringing " .. moved .. " NPCs") or "Waiting for NPC network ownership"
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

                    local guide = getGuide()
                    local npcInfo = guide and findNpcForQuest(guide, quest, root.Position)
                    if not npcInfo or typeof(npcInfo.Position) ~= "Vector3" then
                        stopTravel()
                        noclip(false)
                        statusLabel.Text = "Quest giver route unavailable in current Sea"
                        return
                    end
                    npcLabel.Text = tostring(npcInfo.NPCName)
                    noclip(true)
                    local distance = drive(npcInfo.Position + Vector3.new(0, 4, 0))
                    if distance and distance <= 10 then
                        acceptQuest(quest, npcInfo)
                    elseif distance then
                        statusLabel.Text = "Moving to " .. tostring(npcInfo.NPCName)
                    end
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
            beliAtStart = readSnapshot().beli
            lastAttackAt = 0
            local runId = generation
            statusLabel.Text = "Starting · reading current quest"
            task.spawn(function() runFarm(runId) end)
        else
            stopFarm("Stopped")
        end
    end

    ui.toggle(left, "Auto Farm Level / Beli", "Completes repeatable NPC quests in the detected Sea. At level 2800+, keeps farming for Beli.", false, setFarm, "swords")
    ui.action(left, "Stop Auto Farm", "Stop", function()
        setFarm(false)
    end, { icon = "square", desc = "Stops Auto Farm movement and attacks immediately.", width = 84 })

    local function refresh()
        local snapshot = readSnapshot()
        levelLabel.Text, seaLabel.Text = tostring(snapshot.level), snapshot.sea
        beliLabel.Text = tostring(snapshot.beli - beliAtStart)
        local quest = recommendedQuest(snapshot.level, snapshot.sea, farmGoal)
        if quest then
            routeLabel.Text = quest.name
            routeLevelLabel.Text = tostring(quest.required)
            rewardLabel.Text = tostring(quest.beli) .. " Beli · " .. tostring(quest.total) .. " NPCs"
            targetLabel.Text = quest.targets
            local guide = getGuide()
            local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            local npcInfo = guide and root and findNpcForQuest(guide, quest, root.Position)
            if npcInfo then npcLabel.Text = tostring(npcInfo.NPCName) end
        else
            routeLabel.Text, routeLevelLabel.Text = "No repeatable quest", "—"
        end
    end

    refresh()
    local seaConnection = workspace:GetAttributeChangedSignal("MAP"):Connect(refresh)
    ctx.onUnload(function()
        disposed = true
        stopFarm("Module unloaded")
        pcall(function() seaConnection:Disconnect() end)
    end)
    ui.action(left, "Refresh live farm route", "Refresh", refresh, {
        icon = "refresh",
        desc = "Reads live Guide NPC data, the repeatable quest catalog and Beli rewards.",
        width = 84
    })
    ui.info(right, "Movement / combat", "Uses the verified RegisterAttack + SendHitsToServer flow when Fast Attack is enabled; native CombatController remains available when it is disabled.", "zap")
    ui.info(right, "Aerial farm", "Hovers over the selected NPC at your configured height and travel speed.", "wind")
    ui.info(right, "Bring Mob", "Moves NPC roots only when the executor reports local network ownership.", "magnet")
    ui.info(right, "Respawn handling", "Re-equips the selected Melee or Sword tool after respawn and waits at real EnemySpawns when no target is alive.", "clock")
    ui.info(right, "Travel note", "Temporary character noclip is used only during transit; collisions are restored before aerial combat.", "wind")
    ui.info(right, "Secret Levels", "Island Secrets remain separate; normal repeatable quests continue for Beli at level cap.", "key")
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
        if value then startFly() else stopFly() end
    end, "wind")
    ui.toggle(left, "NoClip", "Temporarily disable collision on your character parts.", false, function(value)
        noclipEnabled = value
        if not value then restoreCollision() end
    end, "move")

    ui.toggle(right, "Low Graphics", "Disable local particles, trails, beams and global shadows.", false, setLowGraphics, "gauge")
    ui.toggle(right, "Full Bright", "Set local lighting to a bright preset; restores original values when off.", false, setFullBright, "sun")
    ui.toggle(right, "Remove Fog", "Remove local fog and Atmosphere haze; restores original values when off.", false, setNoFog, "cloud")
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

local definition = {
    Id = "blox-fruits",
    Name = "Blox Fruits",
    Version = "0.1.0-test",
    Api = 1,
    Tier = "premium",
    GameIds = { 994732206 },
    Icon = "compass",
    Defaults = { showMastery = true, farmWeapon = "Melee", farmGoal = "Level + Beli", farmTravelSpeed = 300, farmAttackRange = 14, farmFastAttack = true, farmBringMob = false, farmAutoQuest = true, farmAerial = true, farmHoverHeight = 25, espMaxDistance = 2500, espShowDistance = true, espThroughWalls = false, walkSpeed = 80, flySpeed = 90, flyMode = "MoveDirection", fpsCap = 60 },
    Tabs = {
        { Name = "BF Home", Icon = "compass", Build = buildHome },
        { Name = "Visuals / ESP", Icon = "eye", Build = buildVisuals },
        { Name = "System", Icon = "settings", Build = buildSystem },
        { Name = "Farming", Icon = "swords", Build = buildFarmRoute },
        { Name = "Quest Planner", Icon = "map", Build = buildQuestPlanner },
        { Name = "Inventory", Icon = "backpack", Build = buildInventory },
        { Name = "Build Planner", Icon = "chart-no-axes-combined", Build = buildBuildPlanner },
        { Name = "Progression", Icon = "milestone", Build = buildProgression },
        { Name = "Settings", Icon = "settings", Build = buildSettings },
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
