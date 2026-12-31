-- BRAWL EMPIRE | Blox Fruits module (TEST)
-- TEST module: live player data, local ESP, movement and graphics controls; game automation is being added incrementally.
-- No opponent inspection, combat automation, remote invocation, aim assistance or anti-cheat interference.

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
    ui.info(right, "Fair-play boundary", "No aimbot, silent aim, PvP targeting, automated attacks or anti-cheat bypass.", "shield")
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
    local weaponOptions = { "Melee", "Sword", "Blox Fruit", "Gun" }
    local levelLabel = ui.info(left, "Player level", "Reading…", "activity")
    local seaLabel = ui.info(left, "Detected Sea", "Reading Workspace.MAP…", "waves")
    local routeLabel = ui.info(left, "Recommended route", "Checking GuideModule…", "map")
    local npcLabel = ui.info(left, "Quest NPC", "—", "user")
    local targetLabel = ui.info(left, "Quest targets", "—", "target")
    local mobLabel = ui.info(right, "Matching NPCs nearby", "—", "users")
    local routeLevelLabel = ui.info(right, "Guide level", "—", "book_open")
    local statusLabel = ui.info(right, "Farm status", "Preview only · no movement or combat automation", "shield")
    local sourceLabel = ui.info(right, "Route source", "GuideModule + current Sea only", "database")
    ui.info(right, "Beli farming", "Repeatable NPC quests still award Beli at the normal level cap; XP is not the stop condition.", "coins")
    ui.info(right, "Secret Levels", "The extra 200 levels (2800–3000) come from First Sea Island Secrets, not ordinary NPC quest XP.", "key")

    local selectedWeaponLabel = ui.info(left, "Selected weapon", selectedWeapon, "swords")
    ui.dropdown(left, "Select Weapon", weaponOptions, function(value)
        if table.find(weaponOptions, value) then
            selectedWeapon = value
            selectedWeaponLabel.Text = value
            ctx.settings.farmWeapon = value
            ctx.save()
        end
    end)

    local function refresh()
        local snapshot = readSnapshot()
        levelLabel.Text, seaLabel.Text = tostring(snapshot.level), snapshot.sea
        local guideModule = ReplicatedStorage:FindFirstChild("GuideModule")
        local enemiesFolder = workspace:FindFirstChild("Enemies")
        local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if not guideModule or not root then
            routeLabel.Text, npcLabel.Text, targetLabel.Text = "Guide or character unavailable", "—", "—"
            mobLabel.Text, routeLevelLabel.Text = "—", "—"
            return
        end

        local ok, guide = pcall(require, guideModule)
        if not ok or type(guide) ~= "table" or type(guide.GetNearestNPC) ~= "function" then
            routeLabel.Text, npcLabel.Text, targetLabel.Text = "GuideModule unavailable", "—", "—"
            mobLabel.Text, routeLevelLabel.Text = "—", "—"
            return
        end

        local bestLevel
        pcall(function() bestLevel = guide:GetBestQuestLevel(snapshot.level) end)
        routeLevelLabel.Text = bestLevel and tostring(bestLevel) or "No standard quest level found"

        local routeOk, route = pcall(function()
            return guide:GetNearestNPC(root.Position, snapshot.level)
        end)
        if not routeOk or type(route) ~= "table" or typeof(route[1]) ~= "Vector3" then
            routeLabel.Text = "No route returned by GuideModule"
            npcLabel.Text, targetLabel.Text, mobLabel.Text = "—", "—", "0"
            return
        end

        local routePosition = route[1]
        local npcName = tostring(route[2] or "Unknown NPC")
        local internalName = tostring(route[4] or "")
        routeLabel.Text = npcName
        npcLabel.Text = snapshot.sea .. " · " .. (internalName ~= "" and (npcName .. " · " .. internalName) or npcName)
        local distance = (routePosition - root.Position).Magnitude
        statusLabel.Text = "Route available · " .. tostring(math.floor(distance)) .. " studs away"

        local catalogModule = ReplicatedStorage:FindFirstChild("Quests")
        local questEntries
        if catalogModule and internalName ~= "" then
            local catalogOk, catalog = pcall(require, catalogModule)
            if catalogOk and type(catalog) == "table" then questEntries = catalog[internalName] end
        end
        local targets, targetSet = {}, {}
        for _, quest in ipairs(type(questEntries) == "table" and questEntries or {}) do
            if tonumber(quest.LevelReq) == tonumber(bestLevel) then
                for enemyName, amount in pairs(type(quest.Task) == "table" and quest.Task or {}) do
                    targetSet[enemyName] = true
                    table.insert(targets, enemyName .. " × " .. tostring(amount))
                end
                break
            end
        end
        table.sort(targets)
        targetLabel.Text = #targets > 0 and table.concat(targets, ", ") or "Target details not present in standard quest catalog"

        local matching, alive = 0, 0
        if enemiesFolder then
            for _, enemy in ipairs(enemiesFolder:GetChildren()) do
                if targetSet[enemy.Name] then
                    matching += 1
                    local humanoid = enemy:FindFirstChildOfClass("Humanoid")
                    if humanoid and humanoid.Health > 0 then alive += 1 end
                end
            end
        end
        mobLabel.Text = tostring(alive) .. " alive / " .. tostring(matching) .. " present"
    end

    refresh()
    local seaConnection = workspace:GetAttributeChangedSignal("MAP"):Connect(refresh)
    ctx.onUnload(function() pcall(function() seaConnection:Disconnect() end) end)
    ui.action(left, "Refresh live farm route", "Refresh", refresh, {
        icon = "refresh",
        desc = "Reads the game's own GuideModule route, quest catalog and nearby matching NPCs.",
        width = 84
    })
    ui.info(right, "Automation boundary", "This page does not teleport, accept quests, move NPCs, expand hitboxes or generate attacks.", "shield")
    ui.info(right, "Update 31 note", "If GuideModule has no route, inspect secret-level progression separately; do not fall back to an obsolete level table.", "info")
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
        label.Font = Enum.Font.GothamSemibold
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
    Defaults = { showMastery = true, farmWeapon = "Melee", espMaxDistance = 2500, espShowDistance = true, espThroughWalls = false, walkSpeed = 80, flySpeed = 90, flyMode = "MoveDirection", fpsCap = 60 },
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
