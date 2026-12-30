-- Static tests (plain Lua, no Roblox): run from the repository root with `texlua tests/test_rxre_overlay.lua`.
local function read(path) local f = assert(io.open(path, "rb")) local s = f:read("*a") f:close() return s end
local loaderSource = read("HubV2.rxre.lua")

-- Fixture: the anchored lines and the real recordingRow, as in Panels.lua@62a1d029 and UntitledBoxing@651c2bd.
local ROW = [==[
local function recordingRow(parent)
		local r = srow(parent, "shield", "64748B", "record", 72)
		r.Size = UDim2.new(1, 0, 0, 66)
		for _, o in ipairs(r:GetChildren()) do
		end
		local state = label(r, "hub2.record.na", 9, UDim2.fromOffset(68, 22), UDim2.new(1, -74, 0.5, -11), C.Muted, true)
		state.BackgroundColor3, state.BackgroundTransparency = C.Second, 0.3
		state.TextXAlignment = Enum.TextXAlignment.Center
		round(state, 8)
	end
]==]
local FIXTURE = [==[
	text("record.na", "Unavailable", "No disponible")
	]==] .. ROW .. [==[
    ui.info(right, "Training tip", "Practice one action at a time before combining dash, block and punches.", "graduation-cap")
    local exportLabel = ui.info(right, "Export status", "No session exported yet.", "clipboard")
    end, { icon = "circle", desc = "Starts a fresh manual session; previous unsaved events are cleared.", width = 82 })
    end, { icon = "square", desc = "Stops the session timer and event capture.", width = 82 })
        { icon = "arrow_up", desc = "Tap when the opponent performs an uppercut.", width = 76 })
        { icon = "move", desc = "Mark a normal dodge result.", width = 70 })
    end, { icon = "clipboard", desc = "Copies a timestamped text report using the executor clipboard API when available.", width = 82 })
        local url = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/test/rcu-module-sync/HubV2.native.lua"
]==]

local passed = 0
local function check(value, what) assert(value, "FAILED: " .. what) passed = passed + 1 end

local function runLoader(artifact)
	local out = { warnings = {} }
	local env = setmetatable({
		game = { HttpGet = function(_, url) out.url = url return artifact end },
		loadstring = function(s) out.source = s return function() end end,
		print = function() end,
		warn = function(m) out.warnings[#out.warnings + 1] = m end,
	}, { __index = _G })
	assert(load(loaderSource, "loader", "t", env))()
	return out
end

local out = runLoader(FIXTURE)
check(#out.warnings == 0, "all groups apply")
check(out.url:find("b7751d4da14cc772364559d2072c7408a321c7c2", 1, true), "pinned base")
for _, name in ipairs({ "graduation-cap", "clipboard", "circle", "square", "arrow_up", "move" }) do
	check(not out.source:find('"' .. name .. '"', 1, true), "icon replaced: " .. name)
end
check(out.source:find("test/rxre-linkvertise-current/HubV2.rxre.lua", 1, true), "reload stays on overlay")

-- Privacy row, executed from the patched text with stand-ins for the UI helpers.
local first = assert(out.source:find("local function isRXRE()", 1, true))
local last = assert(out.source:find("round(state, 8)\n\tend", first, true))
local block = out.source:sub(first, last + #"round(state, 8)\n\tend")
local function row(globals)
	local seen = {}
	local any = setmetatable({}, { __index = function() return function() return {} end end })
	local env = {
		type = type, pcall = pcall, string = string, ipairs = ipairs, C = {}, UDim2 = any,
		Enum = { TextXAlignment = {} }, round = function() end,
		srow = function(_, _, _, key) seen.row = key return { GetChildren = function() return {} end } end,
		label = function(_, key) seen.state = key return {} end,
	}
	env._G = env
	for k, v in pairs(globals) do env[k] = v end
	assert(load(block .. "\nrecordingRow({})", "row", "t", env))()
	return seen
end
local function says(value) return function() return value end end

for _, name in ipairs({ "RXRE", "rxre", "RxRe", " RXRE ", "RXRE 1.0.0", "rxre-android" }) do
	local r = row({ identifyexecutor = says(name) })
	check(r.row == "recordx" and r.state == "hub2.recordx.na", "RXRE: " .. name)
end
for _, name in ipairs({ "Delta", "Loki", "LOKI - Game Loaded", "LOKI - Added menus", "RXREX", "Not RXRE", "" }) do
	local r = row({ identifyexecutor = says(name) })
	check(r.row == "record" and r.state == "hub2.record.na", "unchanged: " .. name)
end
check(row({}).row == "record", "both functions missing")
check(row({ getexecutorname = says("rxre") }).row == "recordx", "only getexecutorname")
check(row({ identifyexecutor = function() error("boom") end, getexecutorname = says("RXRE") }).row == "recordx", "first reader errors")
check(row({ identifyexecutor = says(42) }).row == "record", "non-string result")
check(row({ getgenv = says({ identifyexecutor = says("RXRE") }) }).row == "recordx", "getgenv lookup")
check(row({ gethui = says({}), Drawing = {} }).row == "record", "gethui/Drawing do not imply RXRE")

-- A changed anchor skips its whole group and leaves the rest working.
local broken = FIXTURE:gsub('"64748B"', '"000000"')
out = runLoader(broken)
check(#out.warnings == 1 and out.warnings[1]:find("privacy", 1, true), "mismatch warns")
check(not out.source:find("recordx", 1, true), "no half-applied privacy group")
check(out.source:find('"book_open"', 1, true), "other groups still apply")

-- Probe: compiles and runs with and without Drawing.
local probe = read("Diagnostics/RXRE_Probe.lua")
local function runProbe(drawing)
	local lines = {}
	local env = setmetatable({
		Drawing = drawing, Vector2 = { new = function() end }, Color3 = { new = function() end },
		task = { delay = function(_, f) f() end },
		print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end lines[#lines + 1] = table.concat(t, " ") end,
	}, { __index = _G })
	assert(load(probe, "probe", "t", env))()
	return table.concat(lines, "\n")
end
check(runProbe(nil):find("Drawing missing", 1, true), "probe without Drawing")
local removed = 0
check(runProbe({ new = function() return { Remove = function() removed = removed + 1 end } end }):find("HideOnStream write true", 1, true), "probe with Drawing")
check(removed == 2, "probe cleans up")

print("OK: " .. passed .. " checks passed")
