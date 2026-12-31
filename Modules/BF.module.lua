-- BRAWL EMPIRE | Blox Fruits module (TEST)
-- Read-only progression planner and inventory/build reference.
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

local function recommendedQuest(level)
    local module = ReplicatedStorage:FindFirstChild("Quests")
    if not module then return nil end
    local ok, catalog = pcall(require, module)
    if not ok or type(catalog) ~= "table" then return nil end
    local best
    local seriesNames = {}
    for series in pairs(catalog) do table.insert(seriesNames, series) end
    table.sort(seriesNames, function(a, b) return tostring(a) < tostring(b) end)
    for _, series in ipairs(seriesNames) do
        local entries = catalog[series]
        if type(entries) == "table" then
            for _, quest in ipairs(entries) do
                local required = tonumber(quest.LevelReq)
                -- Skip one-time story quests and single-target (boss) quests.
                local repeatable = quest.MeetsRequirements == nil
                local total = 0
                for _, amount in pairs(type(quest.Task) == "table" and quest.Task or {}) do
                    total = total + (tonumber(amount) or 0)
                end
                if repeatable and total > 1 and required and required <= level and (not best or required > best.required) then
                    local targetText = {}
                    for enemy, count in pairs(type(quest.Task) == "table" and quest.Task or {}) do
                        table.insert(targetText, tostring(enemy) .. " × " .. tostring(count))
                    end
                    table.sort(targetText)
                    best = {
                        series = tostring(series),
                        name = tostring(quest.Name or series),
                        required = required,
                        targets = #targetText > 0 and table.concat(targetText, ", ") or "See in-game quest",
                        exp = tonumber(quest.Reward and quest.Reward.Exp) or 0,
                        beli = tonumber(quest.Reward and quest.Reward.Beli) or 0,
                    }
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
    local fruit = ui.info(left, "Blox Fruit", "Reading…", "flame")
    local race = ui.info(left, "Race", "Reading…", "users")
    local beli = ui.info(left, "Beli", "Reading…", "coins")
    local fragments = ui.info(right, "Fragments", "Reading…", "gem")
    local mastery = ui.info(right, "Fruit mastery", "Reading…", "award")
    local equipped = ui.info(right, "Owned tools", "Reading…", "swords")
    local safety = ui.info(right, "Module scope", "Read-only game data and planning tools.", "shield")
    local function refresh()
        local s = readSnapshot()
        level.Text, fruit.Text, race.Text = tostring(s.level), s.fruit, s.race
        beli.Text, fragments.Text, mastery.Text = tostring(s.beli), tostring(s.fragments), tostring(s.fruitMastery)
        equipped.Text = tostring(#s.tools)
    end
    refresh()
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
    local questLabel = ui.info(left, "Suggested quest", "Reading catalog…", "book_open")
    local requirementLabel = ui.info(left, "Required level", "—", "info")
    local targetsLabel = ui.info(left, "Targets", "—", "target")
    local rewardLabel = ui.info(right, "Quest reward", "—", "trophy")
    local sourceLabel = ui.info(right, "Catalog source", "ReplicatedStorage.Quests (read-only)", "database")
    local limitation = ui.info(right, "Navigation", "This planner does not accept quests, teleport, attack or claim rewards.", "shield")
    local function refresh()
        local s = readSnapshot()
        local quest = recommendedQuest(s.level)
        levelLabel.Text = tostring(s.level)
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
    ui.action(left, "Refresh quest recommendation", "Refresh", refresh, {
        icon = "refresh", desc = "Highest repeatable, non-boss quest at or below your level.", width = 82
    })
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

local definition = {
    Id = "blox-fruits",
    Name = "Blox Fruits",
    Version = "0.1.0-test",
    Api = 1,
    Tier = "premium",
    GameIds = { 994732206 },
    PlaceIds = { 100117331123089 },
    Icon = "compass",
    Defaults = { showMastery = true },
    Tabs = {
        { Name = "BF Home", Icon = "compass", Build = buildHome },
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
