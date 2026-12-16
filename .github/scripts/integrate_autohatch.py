import re, subprocess

NEW = r'''    local autoBusy, shownOn, setSwitch = false, false, nil

    local function autoState()
        local E = currentController or controller("EggController")
        if not E then return nil end
        local good, value = pcall(function() return E:isAutoHatching() end)
        if good then return value and true or false end
        return nil
    end

    local function showSwitch(value)
        shownOn = value and true or false
        if setSwitch then setSwitch(shownOn) end
    end

    local function applyAutoHatch(want)
        local function say(msg, kind) ctx.notify("Egg Automation", msg, kind) end
        local E, why = controller("EggController")
        if not E then say("EggController unavailable: " .. short(why), "Error") return end
        currentController, controllerError = E, nil
        local before = autoState()
        if before == nil then say("Cannot read Auto Hatch state.", "Error") return end
        if before == want then return end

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
                    local now = autoState()
                    if now ~= nil and now ~= before then
                        hatchState.Text = now and "Active" or "Inactive"
                        say(now and "Auto Hatch started." or "Auto Hatch stopped.", "Success")
                        return
                    end
                end
            end
        end
        say("No change. " .. table.concat(report, ", "), "Warning")
    end

    shownOn = autoState() == true
    setSwitch = ui.toggle(left, "Auto Hatch", "Native game Auto Hatch", shownOn, function(want)
        if autoBusy then showSwitch(not want) return end
        autoBusy, shownOn = true, want
        task.spawn(function()
            local done, problem = pcall(applyAutoHatch, want)
            if not done then ctx.notify("Egg Automation", "Auto Hatch error: " .. short(problem), "Error") end
            local real = autoState()
            if real == nil then showSwitch(not want) else showSwitch(real) end
            autoBusy = false
        end)
    end, "egg")

    local lastSync = 0
    ctx.connect(game:GetService("RunService").Heartbeat, function()
        if autoBusy or os.clock() - lastSync < 0.5 then return end
        lastSync = os.clock()
        local real = autoState()
        if real ~= nil and real ~= shownOn then showSwitch(real) end
    end)
'''

def read(p):
    with open(p, encoding='utf-8', newline='') as f: return f.read()
def write(p, s):
    with open(p, 'w', encoding='utf-8', newline='') as f: f.write(s)
def once(s, old, new):
    assert s.count(old) == 1, 'marker: ' + old[:60]
    return s.replace(old, new)
def git(*a):
    return subprocess.check_output(['git'] + list(a), text=True).strip()

def syntax(path):
    try:
        subprocess.check_call('test -x /tmp/luau/luau-compile || (curl -fsSL -o /tmp/l.zip https://github.com/luau-lang/luau/releases/download/0.650/luau-ubuntu.zip && unzip -oq /tmp/l.zip -d /tmp/luau && chmod +x /tmp/luau/*)', shell=True)
    except subprocess.CalledProcessError:
        return 'syntax not checked'
    subprocess.check_call(['/tmp/luau/luau-compile', '--null', path])
    return 'luau syntax ok'

mod_path = 'Modules/RCU.module.lua'
mod = read(mod_path)
a = '    ui.action(left, "Toggle native Auto Hatch"'
b = '    ui.action(left, "Inspect egg APIs"'
assert mod.count(a) == 1 and mod.count(b) == 1
mod = mod[:mod.index(a)] + NEW + mod[mod.index(b):]
mod = once(mod, 'Version = "0.2.23-test"', 'Version = "0.2.24-test"')
write(mod_path, mod)

hub = read('testhub.lua')
hub = once(hub, '''\tsw.Activated:Connect(function()\n\t\ton = not on\n\t\ttween(sw, { BackgroundColor3 = on and C.Accent or C.Border })\n\t\ttween(knob, { Position = UDim2.fromOffset(on and 21 or 3, 3) })\n\t\tif callback then callback(on) end\n\tend)\n''', '''\tlocal function set(value)\n\t\ton = value and true or false\n\t\ttween(sw, { BackgroundColor3 = on and C.Accent or C.Border })\n\t\ttween(knob, { Position = UDim2.fromOffset(on and 21 or 3, 3) })\n\tend\n\tsw.Activated:Connect(function()\n\t\tset(not on)\n\t\tif callback then callback(on) end\n\tend)\n\treturn set\n''')

git('config', 'user.name', 'github-actions[bot]')
git('config', 'user.email', '41898282+github-actions[bot]@users.noreply.github.com')
note = syntax(mod_path)
git('add', mod_path)
git('commit', '-m', 'feat(rcu): integrate auto hatch on/off switch (' + note + ')')
sha = git('rev-parse', 'HEAD')
hub, n = re.subn(r'(BrawlEmpire-TestHub/)[0-9a-f]{40}(/Modules/RCU\.module\.lua)', r'\g<1>' + sha + r'\g<2>', hub)
assert n == 1
write('testhub.lua', hub)
note = syntax('testhub.lua')
git('add', 'testhub.lua')
git('commit', '-m', 'fix(test): switch setter and pin integrated RCU module (' + note + ')')
git('push')
