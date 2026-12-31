import pathlib
p = pathlib.Path("Modules/BF.module.lua")
s = p.read_text()

def region(start, end, new):
    global s
    assert s.count(start) == 1, start
    a = s.index(start)
    b = s.index(end, a)
    s = s[:a] + new + s[b:]

def swap(old, new):
    global s
    assert s.count(old) == 1, old
    s = s.replace(old, new)

region("    -- Collect aggro naturally,", "    local function setFarmNoclip", '''    -- Group farming uses natural aggro only; NPC state is never edited.
    local G = { noclip = false, failed = setmetatable({}, { __mode = "k" }) }

''')

swap("        farmEnabled = false\n        generation = generation + 1\n",
     "        farmEnabled = false\n        generation = generation + 1\n        G.batch, G.noclip = nil, false\n")

region("    local function moveToward(", "    local function findWeaponTool()", '''    local function noclip(on)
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

''')

region("    -- Hold a stable aerial offset", "    local function attackTarget(", '''    local BATCH_SIZE, BATCH_SPAN, GROUP_RADIUS, FIGHT_RADIUS, MAX_LEAD = 5, 110, 16, 24, 22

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

    local function fight(near, root)
        local sum, health = Vector3.zero, 0
        for _, model in ipairs(near) do
            local part, hum = alive(model)
            sum = sum + part.Position
            health = health + hum.Health
        end
        local center = sum / #near
        local range = selectedWeapon == "Gun" and math.max(attackRange, 35) or attackRange
        local height = math.clamp(range - 4, 3, 8)
        local target = nearestModel(near, center)
        local targetPos = rootOf(target).Position
        local hover = (targetPos - (center + Vector3.new(0, height, 0))).Magnitude <= range - 1 and center or targetPos
        drive(hover + Vector3.new(0, height, 0), 60)
        local now = os.clock()
        if G.count ~= #near then G.count, G.health, G.hitAt = #near, health, now end
        if health < G.health then G.hitAt = now end
        G.health = health
        local sent = attackTarget(nearestModel(near, root.Position))
        if not sent then
            G.hitAt = now
            statusLabel.Text = "Group ready · " .. #near .. " NPCs · moving into weapon range"
        elseif now - G.hitAt > 4 then
            statusLabel.Text = "Attacking group · no damage registered (check weapon/range)"
        else
            statusLabel.Text = "Attacking group · " .. #near .. " NPCs"
        end
    end

''')

swap("local attackInterval = fastAttackEnabled and 0.12 or 0.35", "local attackInterval = 0.12")

new_tick = '''                local character = player.Character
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
                    if #far > 0 and (not fighting or #near == 0) then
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

'''
region('''                local character = player.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                local root = character and character:FindFirstChild("HumanoidRootPart")
                if character and character ~= lureCharacter''', "            if ok then\n                failures = 0", new_tick)

swap("            task.wait(0.2)\n        end\n        stopTravel()\n        setFarmNoclip(false)",
     "            task.wait(0.1)\n        end\n        stopTravel()\n        noclip(false)")
swap("    local function attackTarget(target)", "    function attackTarget(target)")
swap("    local BATCH_SIZE, BATCH_SPAN,", "    local attackTarget\n    local BATCH_SIZE, BATCH_SPAN,")
p.write_text(s)
