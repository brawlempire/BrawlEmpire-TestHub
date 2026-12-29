-- BRAWL EMPIRE | RXRE probe. Reports the executor name and tests Drawing.HideOnStream.
-- Screen-record while it runs: the texts stay for 30 s. A successful write is NOT proof; the video is.
local env = (getgenv and getgenv()) or _G
local function say(...) print("[RXRE-CHECK]", ...) end

for _, key in ipairs({ "identifyexecutor", "getexecutorname" }) do
	local fn = env[key] or (key == "identifyexecutor" and identifyexecutor) or (key == "getexecutorname" and getexecutorname)
	if type(fn) == "function" then
		say(key, pcall(fn))
	else
		say(key, "missing")
	end
end

local lib = env.Drawing or Drawing
if not lib then
	say("Drawing", "missing")
	return
end

local made = {}
local function show(caption, y, hidden)
	local ok, text = pcall(lib.new, "Text")
	if not ok then
		say("Drawing.new failed", text)
		return
	end
	made[#made + 1] = text
	pcall(function()
		text.Text, text.Size, text.Position = caption, 28, Vector2.new(120, y)
		text.Color, text.Outline = Color3.new(1, 1, 1), true
		text.Visible = true
	end)
	if hidden then
		local wrote, problem = pcall(function() text.HideOnStream = true end)
		local read, value = pcall(function() return text.HideOnStream end)
		say("HideOnStream write", wrote, problem, "read", read, value)
	end
end

show("A - HideOnStream = true", 160, true)
show("B - normal (control)", 200, false)
say("Start recording now. In the video, B must appear; check whether A appears.")
task.delay(30, function()
	for _, object in ipairs(made) do pcall(function() object:Remove() end) end
	say("probe removed")
end)
