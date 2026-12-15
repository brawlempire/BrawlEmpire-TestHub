-- BRAWL EMPIRE | Rebirth Champions: Ultimate module
-- API 1 | PlaceId restricted | English-first | safe, explicit actions only
-- Load after the Brawl Empire hub has exposed getgenv().BrawlEmpire.

local env = (getgenv and getgenv()) or _G
local Core = env.BrawlEmpire
if type(Core) ~= "table" or Core.API ~= 1 or type(Core.Modules) ~= "table" then
    warn("[BrawlEmpire RCU] Load Brawl Empire first (Core API 1 required).")
    return false
end

local PLACE_ID = 74260430392611
if game.PlaceId ~= PLACE_ID then
    warn("[BrawlEmpire RCU] This module only supports Rebirth Champions: Ultimate.")
    return false
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer

local function controller(name)
    local ok, result = pcall(function()
        return require(player.PlayerScripts.Client.Controllers[name])
    end)
    if ok then return result end
    return nil, tostring(result)
end

local function shared(path)
    local node = ReplicatedStorage:FindFirstChild("Shared")
    if not node then return nil, "Shared folder unavailable" end
    for part in string.gmatch(path, "[^%.]+") do
        node = node and node:FindFirstChild(part)
        if not node then return nil, "Missing Shared." .. path end
    end
    local ok, result = pcall(require, node)
    if ok then return result end
    return nil, tostring(result)
end

local function service(name)
    local ok, Knit = pcall(function() return require(ReplicatedStorage.Packages.Knit) end)
    if not ok then return nil, "Knit unavailable: " .. tostring(Knit) end
    local ok2, result = pcall(function() return Knit.GetService(name) end)
    if ok2 then return result end
    return nil, tostring(result)
end

local function readData()
    local c, why = controller("DataController")
    if not c then return nil, why end
    local ok, data = pcall(function() return c:getData() end)
    if ok and type(data) == "table" then return data end
    return nil, tostring(data)
end

local function eggList()
    local list, why = shared("List.Pets.Eggs")
    if type(list) == "table" then return list end
    return nil, why or "Egg definitions unavailable"
end

local function sortedKeys(tbl)
    local out = {}
    if type(tbl) ~= "table" then return out end
    for k in pairs(tbl) do out[#out + 1] = tostring(k) end
    table.sort(out)
    return out
end

local function short(v)
    local s = tostring(v)
    if #s > 100 then return s:sub(1, 97) .. "..." end
    return s
end

local function makeTab(ctx, page, name, iconName)
    local ui = ctx.ui
    local left = ui.section(page.left, name, iconName)
    local right = ui.section(page.right, "Live diagnostics", "activity")
    return left, right
end

local function addStatus(ui, parent, title, value, iconName)
    ui.info(parent, title, value or "Unavailable", iconName)
end

local function buildEggs(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Egg Automation", "egg")
    local status = ui.info(left, "Current egg", "Checking...", "egg")
    local hatchState = ui.info(left, "Auto hatch", "Unknown", "activity")
    local listStatus = ui.info(right, "Egg definitions", "Checking...", "list")
    local currentController, controllerError = controller("EggController")
    local eggs, eggError = eggList()

    if currentController then
        local ok, value = pcall(function() return currentController:getCurrentEgg() end)
        status.Text = ok and (value ~= "" and tostring(value) or "Not near an egg") or "Read failed"
        local ok2, active = pcall(function() return currentController:isAutoHatching() end)
        hatchState.Text = ok2 and (active and "Active" or "Inactive") or "Read failed"
    else
        status.Text = "Controller unavailable"
        hatchState.Text = short(controllerError)
    end

    if eggs then
        local keys = sortedKeys(eggs)
        listStatus.Text = tostring(#keys) .. " definitions found"
        local preview = {}
        for i = 1, math.min(#keys, 12) do preview[#preview + 1] = keys[i] end
        addStatus(ui, right, "Egg IDs (first 12)", table.concat(preview, ", "), "list")
    else
        listStatus.Text = short(eggError)
    end

    ui.action(left, "Open current egg", "Open", function()
        local E = controller("EggController")
        if not E then ctx.notify("Egg Automation", "EggController unavailable", "Error") return end
        local ok, current = pcall(function() return E:getCurrentEgg() end)
        if not ok or current == "" then
            ctx.notify("Egg Automation", "Move next to an egg first", "Warning")
            return
        end
        local okState, active = pcall(function() return E:isAutoHatching() end)
        if okState and active then
            ctx.notify("Egg Automation", "Auto hatch is already active", "Info")
            return
        end
        task.spawn(function()
            local opened, err = pcall(function() E:openEgg(2, true) end)
            if opened then
                ctx.notify("Egg Automation", "Requested auto hatch for " .. tostring(current), "Success")
            else
                ctx.notify("Egg Automation", "Open failed: " .. tostring(err), "Error")
            end
        end)
    end, { icon = "play", desc = "Uses the game's existing Auto button for the egg beside your character.", width = 76 })

    ui.action(right, "Refresh egg data", "Refresh", function()
        local fresh, why = eggList()
        local E = controller("EggController")
        local current = "Unavailable"
        if E then
            local ok, v = pcall(function() return E:getCurrentEgg() end)
            if ok then current = v ~= "" and tostring(v) or "Not near an egg" end
        end
        status.Text = current
        listStatus.Text = fresh and (tostring(#sortedKeys(fresh)) .. " definitions found") or short(why)
        ctx.notify("Egg Automation", "Live data refreshed", "Success")
    end, { icon = "refresh-cw", desc = "Re-reads game-provided egg definitions and current egg.", width = 76 })

    ui.info(left, "Safety", "No automatic spending loop. The game controls hatch cost and eligibility.", "shield")
end

local function buildIndex(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Index Assistant", "book-open")
    local data, why = readData()
    addStatus(ui, left, "Player data", data and "Connected" or short(why), "database")
    addStatus(ui, right, "Index data", "Needs live schema verification", "book-open")
    ui.action(left, "Inspect collection fields", "Inspect", function()
        local fresh, err = readData()
        if not fresh then ctx.notify("Index Assistant", tostring(err), "Error") return end
        local keys = sortedKeys(fresh)
        local found = {}
        for _, k in ipairs(keys) do
            if k:lower():find("pet", 1, true) or k:lower():find("index", 1, true) or k:lower():find("discover", 1, true) then
                found[#found + 1] = k
            end
        end
        addStatus(ui, right, "Collection-related fields", #found > 0 and table.concat(found, ", ") or "No obvious fields found", "search")
        ctx.notify("Index Assistant", "Read-only collection scan complete", "Success")
    end, { icon = "scan-search", desc = "Read-only scan; does not equip, sell, hatch, or modify pets.", width = 76 })
    ui.info(left, "Next step", "Connect the verified Index Machine schema before calculating missing pets or rewards.", "info")
end

local function buildProgression(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Progression Assistant", "trending-up")
    ui.action(left, "Refresh progression data", "Refresh", function()
        local data, why = readData()
        if not data then ctx.notify("Progression", tostring(why), "Error") return end
        local fields = {}
        for _, k in ipairs(sortedKeys(data)) do
            local low = k:lower()
            if low:find("upgrade", 1, true) or low:find("rebirth", 1, true) or low:find("world", 1, true) or low:find("quest", 1, true) then
                fields[#fields + 1] = k
            end
        end
        addStatus(ui, right, "Progress fields", #fields > 0 and table.concat(fields, ", ") or "No matching fields", "list")
        ctx.notify("Progression", "Read-only data refreshed", "Success")
    end, { icon = "refresh-cw", desc = "Detects real progression fields before making recommendations.", width = 76 })
    addStatus(ui, left, "Automation", "Recommendations only until upgrade costs and server responses are mapped.", "shield")
end

local function buildMining(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Mining Assistant", "pickaxe")
    ui.action(left, "Check mining interfaces", "Scan", function()
        local names = { "MiningController", "MineController", "MiningService", "Mining" }
        local found = {}
        for _, name in ipairs(names) do
            local obj = controller(name)
            if obj then found[#found + 1] = name end
            local svc = service(name)
            if svc then found[#found + 1] = name .. " service" end
        end
        addStatus(ui, right, "Detected interfaces", #found > 0 and table.concat(found, ", ") or "No known mining interface", "search")
        ctx.notify("Mining", "Interface scan complete", "Success")
    end, { icon = "scan", desc = "Read-only interface discovery; no mining actions are sent.", width = 76 })
    addStatus(ui, left, "Status", "Waiting for verified mining controller, resources, and task schema.", "info")
end

local function buildDungeon(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Dungeon Assistant", "castle")
    ui.action(left, "Check dungeon interfaces", "Scan", function()
        local names = { "DungeonController", "DungeonService", "MinigameController", "AdventureController" }
        local found = {}
        for _, name in ipairs(names) do
            if controller(name) then found[#found + 1] = name end
            if service(name) then found[#found + 1] = name .. " service" end
        end
        addStatus(ui, right, "Detected interfaces", #found > 0 and table.concat(found, ", ") or "No known dungeon interface", "search")
        ctx.notify("Dungeon Assistant", "Interface scan complete", "Success")
    end, { icon = "scan", desc = "Read-only interface discovery; no dungeon actions are sent.", width = 76 })
    addStatus(ui, left, "Status", "Waiting for verified dungeon activities, cooldowns, and rewards.", "info")
end

local function buildEvents(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Event Manager", "calendar-days")
    ui.action(left, "Check event data", "Scan", function()
        local vars, why = shared("Variables")
        if type(vars) ~= "table" then
            addStatus(ui, right, "Event variables", short(why), "calendar")
            ctx.notify("Events", "Event data unavailable", "Warning")
            return
        end
        local matches = {}
        for k, v in pairs(vars) do
            local low = tostring(k):lower()
            if low:find("event", 1, true) or low:find("season", 1, true) or low:find("limited", 1, true) then
                matches[#matches + 1] = tostring(k) .. "=" .. short(v)
            end
        end
        table.sort(matches)
        addStatus(ui, right, "Event-related variables", #matches > 0 and table.concat(matches, " | ") or "No event variables found", "list")
        ctx.notify("Events", "Read-only event scan complete", "Success")
    end, { icon = "scan", desc = "Reads game variables only; does not claim or spend event rewards.", width = 76 })
    addStatus(ui, left, "Status", "Event eggs and rewards will be enabled after live event schema verification.", "info")
end

local function buildMarket(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Market & Minions", "store")
    local selectedLabel, selectedIndex = nil, nil
    local confirmAction, confirmUntil = nil, 0
    local minPricePercent = tonumber(ctx.settings.MarketMinPrice) or 50
    local minPrice = 0.5
    local status = ui.info(left, "Market status", "Not inspected", "store")
    local selection = ui.info(left, "Selected item", "None", "package")
    local safety = ui.info(right, "Sale protection", "Material reservation enabled", "shield")

    local function getMarketSnapshot()
        local data, why = readData()
        if not data then return nil, why end
        local market, marketWhy = shared("List.Village.VillageMarket")
        if type(market) ~= "table" then return nil, marketWhy or "Market list unavailable" end
        local util, utilWhy = shared("Util")
        if type(util) ~= "table" or not util.minionVillageUtils or not util.itemUtils then
            return nil, utilWhy or "Market utilities unavailable"
        end
        -- Knit is stored under ReplicatedStorage.Packages, not Shared.
        local okK, knitModule = pcall(function() return require(ReplicatedStorage.Packages.Knit) end)
        if not okK then return nil, tostring(knitModule) end
        local reserved = {}
        local function itemKey(item)
            return tostring(item:getClass()) .. ":" .. tostring(item:getName())
        end
        local buildings = shared("List.Buildings")
        if type(buildings) ~= "table" then return nil, "Cannot verify reserved building materials; selling disabled" end
        local countBuildings = 0
        for id, building in pairs(buildings) do
            if building.minionVillage then
                countBuildings = countBuildings + 1
                if not ((data.buildings or {})[id]) then
                    for _, item in pairs(building.required or {}) do reserved[itemKey(item)] = true end
                end
            end
        end
        if countBuildings == 0 then return nil, "Building requirements unavailable; selling disabled" end
        pcall(function()
            local upgrades = shared("List.Village.VillageUpgrades")
            for name, upgrade in pairs(upgrades) do
                local current = data.villageUpgrades and data.villageUpgrades[name] or 0
                local nextUpgrade = upgrade.upgrades[current + 1]
                if nextUpgrade and nextUpgrade.cost and nextUpgrade.cost:getName() ~= "villageCoins" then
                    reserved[itemKey(nextUpgrade.cost)] = true
                end
            end
        end)
        local now = knitModule.serverTimeNow
        local rows = {}
        for id, entry in pairs(market) do
            local item = entry.item
            if item then
                local amountItem = util.itemUtils.getItemFromNameAndClass(data, item:getName(), item:getClass())
                local amount = amountItem and amountItem:getAmount() or 0
                local okPrice, _, position = pcall(util.minionVillageUtils.getMarketPrice, id, now)
                rows[#rows + 1] = {
                    id = id, item = item, name = tostring(item:getName()),
                    class = tostring(item:getClass()), amount = tonumber(amount) or 0,
                    reserved = reserved[itemKey(item)] == true,
                    pricePosition = okPrice and tonumber(position) or nil,
                }
            end
        end
        table.sort(rows, function(a,b) return tostring(a.id) < tostring(b.id) end)
        return { data = data, rows = rows, market = market }
    end

    local snapshot, snapshotError = getMarketSnapshot()
    local optionMap, options = {}, {}
    if snapshot then
        for _, row in ipairs(snapshot.rows) do
            local label = tostring(row.id) .. " — " .. row.name
            optionMap[label] = row
            options[#options + 1] = label
        end
    end
    if #options == 0 then options = { "No market items available" } end

    ui.dropdown(left, "Market item", options, function(value)
        local row = optionMap[value]
        selectedLabel, selectedIndex = value, row and row.id or nil
        selection.Text = value
        confirmAction, confirmUntil = nil, 0
    end)

    local function renderMarket(snap)
        if not snap then return end
        local available, reservedCount = 0, 0
        for _, row in ipairs(snap.rows) do
            if row.amount > 0 and not row.reserved and row.pricePosition and row.pricePosition >= minPrice then
                available = available + 1
            end
            if row.reserved then reservedCount = reservedCount + 1 end
        end
        status.Text = tostring(#snap.rows) .. " listings | " .. tostring(available) .. " sellable above threshold"
        safety.Text = tostring(reservedCount) .. " listings protected as building/upgrade materials"
        if selectedIndex ~= nil then
            for _, row in ipairs(snap.rows) do
                if row.id == selectedIndex then
                    selection.Text = row.name .. " | qty " .. row.amount
                        .. " | price tier " .. tostring(row.pricePosition or "?")
                        .. (row.reserved and " | RESERVED" or "")
                    break
                end
            end
        end
    end

    if snapshot then renderMarket(snapshot) else status.Text = short(snapshotError) end
    ui.slider(left, "Minimum market price (%)", 0, 100, minPricePercent, function(value)
        minPricePercent = value
        minPrice = value / 100
        ctx.settings.MarketMinPrice = value
        ctx.save()
        if snapshot then renderMarket(snapshot) end
    end)

    ui.action(left, "Refresh market snapshot", "Refresh", function()
        local fresh, why = getMarketSnapshot()
        if not fresh then status.Text = short(why) ctx.notify("Market", tostring(why), "Error") return end
        snapshot = fresh
        renderMarket(snapshot)
        ctx.notify("Market", "Market and inventory refreshed", "Success")
    end, { icon = "refresh-cw", desc = "Rechecks inventory, market prices, and protected materials.", width = 76 })

    ui.action(left, "Sell selected item", "Sell", function()
        if selectedIndex == nil then ctx.notify("Market", "Select a market item first", "Warning") return end
        local fresh, why = getMarketSnapshot()
        if not fresh then ctx.notify("Market", tostring(why), "Error") return end
        snapshot = fresh
        local chosen
        for _, row in ipairs(fresh.rows) do if row.id == selectedIndex then chosen = row break end end
        if not chosen then ctx.notify("Market", "Selected listing no longer exists; refresh selection", "Warning") return end
        if chosen.reserved then ctx.notify("Market", "Sale blocked: item is reserved for a building or upgrade", "Warning") return end
        if chosen.amount <= 0 then ctx.notify("Market", "No inventory quantity available", "Warning") return end
        if not chosen.pricePosition or chosen.pricePosition < minPrice then
            ctx.notify("Market", "Sale blocked by minimum price threshold", "Warning") return
        end
        local key = tostring(chosen.id)
        if confirmAction ~= key or os.clock() > confirmUntil then
            confirmAction, confirmUntil = key, os.clock() + 8
            ctx.notify("Market", "Tap Sell again within 8 seconds to sell one listing", "Warning")
            return
        end
        confirmAction, confirmUntil = nil, 0
        local svc, err = service("MinionVillageService")
        if not svc or type(svc.sellMarketItem) ~= "function" then
            ctx.notify("Market", tostring(err or "sellMarketItem unavailable"), "Error")
            return
        end
        task.spawn(function()
            local ok, response, extra = pcall(function()
                local result = svc:sellMarketItem(chosen.id)
                if type(result) == "table" and result.await then
                    local values = table.pack(result:await())
                    if not values[1] then error(tostring(values[2])) end
                    return values[2], values[3]
                end
                return result
            end)
            if not ok then ctx.notify("Market", tostring(response), "Error") return end
            if response ~= true then
                ctx.notify("Market", "Server did not confirm sale: " .. tostring(response) .. " " .. tostring(extra), "Warning")
                return
            end
            task.wait(1)
            local after, afterError = getMarketSnapshot()
            if after then snapshot = after renderMarket(after) end
            ctx.notify("Market", after and "Server confirmed sale; inventory refreshed" or ("Sale returned true; refresh failed: " .. tostring(afterError)), after and "Success" or "Warning")
        end)
    end, { icon = "coins", desc = "Two taps within 8 seconds. Sells only the selected listing, never protected materials.", width = 76 })

    ui.info(left, "Minion pickup", "Manual two-tap confirmation; lowest tier first.", "hand")
    ui.action(left, "Inspect placed minions", "Inspect", function()
        local data, why = readData()
        if not data then ctx.notify("Pickup", tostring(why), "Error") return end
        local placed = data.minionVillagePlaced
        local ids = {}
        if type(placed) == "table" then
            for id, m in pairs(placed) do
                if type(m) == "table" then ids[#ids + 1] = { id = id, name = tostring(m.nm), tier = tonumber(tostring(m.nm):match("(%d+)$")) or 0, since = tonumber(m.since) or 0 } end
            end
        end
        table.sort(ids, function(a,b) if a.tier ~= b.tier then return a.tier < b.tier end if a.since ~= b.since then return a.since > b.since end return tostring(a.id) < tostring(b.id) end)
        addStatus(ui, right, "Placed minions", tostring(#ids), "users")
        addStatus(ui, right, "Next pickup", ids[1] and (ids[1].name .. " (tier " .. ids[1].tier .. ")") or "None", "hand")
        ctx.notify("Pickup", "Placed-minion data refreshed", "Success")
    end, { icon = "scan", desc = "Read-only inventory inspection.", width = 76 })

    local confirmId, confirmAt = nil, 0
    ui.action(left, "Pick up one minion", "Pick Up", function()
        local data, why = readData()
        if not data then ctx.notify("Pickup", tostring(why), "Error") return end
        local placed = data.minionVillagePlaced
        if type(placed) ~= "table" then ctx.notify("Pickup", "Placed-minion data unavailable", "Warning") return end
        local ids = {}
        for id, m in pairs(placed) do
            if type(m) == "table" then ids[#ids + 1] = { id = id, tier = tonumber(tostring(m.nm):match("(%d+)$")) or 0, since = tonumber(m.since) or 0, name = tostring(m.nm) } end
        end
        table.sort(ids, function(a,b) if a.tier ~= b.tier then return a.tier < b.tier end if a.since ~= b.since then return a.since > b.since end return tostring(a.id) < tostring(b.id) end)
        local chosen = ids[1]
        if not chosen then ctx.notify("Pickup", "No placed minions found", "Info") return end
        if confirmId ~= chosen.id or os.clock() > confirmAt then
            confirmId, confirmAt = chosen.id, os.clock() + 8
            ctx.notify("Pickup", "Tap again within 8 seconds to pick up " .. chosen.name, "Warning")
            return
        end
        confirmId, confirmAt = nil, 0
        local svc, err = service("MinionVillageService")
        if not svc or type(svc.pickUpMinion) ~= "function" then ctx.notify("Pickup", tostring(err or "pickUpMinion unavailable"), "Error") return end
        task.spawn(function()
            local ok, response = pcall(function()
                local result = svc:pickUpMinion(chosen.id)
                if type(result) == "table" and result.await then
                    local values = table.pack(result:await())
                    if not values[1] then error(tostring(values[2])) end
                    return values[2]
                end
                return result
            end)
            if not ok then ctx.notify("Pickup", tostring(response), "Error") return end
            if response ~= true then ctx.notify("Pickup", "Server did not confirm pickup: " .. tostring(response), "Warning") return end
            task.wait(1)
            local fresh = readData()
            local stillThere = fresh and fresh.minionVillagePlaced and fresh.minionVillagePlaced[chosen.id] ~= nil
            ctx.notify("Pickup", stillThere and "Server returned true but minion still appears placed; verify in-game." or "Pickup confirmed by server and refreshed data.", stillThere and "Warning" or "Success")
        end)
    end, { icon = "hand", desc = "Two taps within 8 seconds. Picks up one lowest-tier placed minion only.", width = 76 })
end

local definition = {
    Id = "rebirth-champions-ultimate",
    Name = "Rebirth Champions: Ultimate",
    Version = "0.1.0-test",
    Api = 1,
    Tier = "premium",
    PlaceIds = { PLACE_ID },
    Icon = "egg",
    Defaults = { },
    Tabs = {
        { Name = "RCU Eggs", Icon = "egg", Build = buildEggs },
        { Name = "RCU Index", Icon = "book-open", Build = buildIndex },
        { Name = "RCU Progression", Icon = "trending-up", Build = buildProgression },
        { Name = "RCU Mining", Icon = "pickaxe", Build = buildMining },
        { Name = "RCU Dungeons", Icon = "castle", Build = buildDungeon },
        { Name = "RCU Events", Icon = "calendar-days", Build = buildEvents },
        { Name = "RCU Market", Icon = "store", Build = buildMarket },
    },
}
local ok, result = Core.Modules.register(definition)
if not ok then
    warn("[BrawlEmpire RCU] Registration failed: " .. tostring(result))
    return false
end
if Core.Modules.booted then Core.Modules.load(definition.Id) end
return true
