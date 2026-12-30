-- BRAWL EMPIRE | Hub V2 + RXRE compatibility overlay (TEST)
-- Loads the pinned Hub V2 build and applies exact, all-or-nothing text edits per group.
-- The pinned artifact uses the current Linkvertise provider registration and TEST API endpoint.
local REPO = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/"
local BASE_URL = REPO .. "b7751d4da14cc772364559d2072c7408a321c7c2/HubV2.native.lua"
local SELF_URL = REPO .. "test/rxre-linkvertise-current/HubV2.rxre.lua"

-- RXRE is identified only through the executor's own functions, never through console text.
local DETECTOR = [==[local function isRXRE()
		local env = (getgenv and getgenv()) or _G
		local readers = { env.identifyexecutor or identifyexecutor or false, env.getexecutorname or getexecutorname or false }
		for i = 1, 2 do
			if type(readers[i]) == "function" then
				local ok, name = pcall(readers[i])
				if ok and type(name) == "string" then
					local n = string.lower(name):match("^%s*(.-)%s*$")
					if n == "rxre" or n:match("^rxre[^%a]") then return true end
				end
			end
		end
		return false
	end
	local function recordingRow(parent)
		local rxre = isRXRE()]==]

local GROUPS = {
	-- RXRE dev guidance: only Drawing objects support HideOnStream. This menu is Roblox UI, so the row
	-- stays non-interactive and says so. Other executors keep the previous text.
	{ name = "privacy", edits = {
		{ [==[text("record.na", "Unavailable", "No disponible")]==],
		  [==[text("record.na", "Unavailable", "No disponible")
	text("recordx", "Hide from recording", "Ocultar de la grabación")
	text("recordx.d", "RXRE only hides Drawing objects. This menu is not one, so it can appear in recordings.", "RXRE solo oculta objetos Drawing. Este menú no lo es y puede salir en grabaciones.")
	text("recordx.na", "Not covered", "No cubierto")]==] },
		{ [==[local function recordingRow(parent)]==], DETECTOR },
		{ [==[local r = srow(parent, "shield", "64748B", "record", 72)]==],
		  [==[local r = srow(parent, "shield", "64748B", rxre and "recordx" or "record", 72)]==] },
		{ [==[label(r, "hub2.record.na", 9,]==], [==[label(r, rxre and "hub2.recordx.na" or "hub2.record.na", 9,]==] },
	} },
	-- UBG icons that are not registered, mapped to names the same module already uses without warnings.
	{ name = "icons", edits = {
		{ [==[dash, block and punches.", "graduation-cap")]==], [==[dash, block and punches.", "book_open")]==] },
		{ [==["No session exported yet.", "clipboard")]==], [==["No session exported yet.", "save")]==] },
		{ [==[{ icon = "circle", desc = "Starts a fresh]==], [==[{ icon = "activity", desc = "Starts a fresh]==] },
		{ [==[{ icon = "square", desc = "Stops the session]==], [==[{ icon = "x", desc = "Stops the session]==] },
		{ [==[{ icon = "arrow_up", desc = "Tap when]==], [==[{ icon = "zap", desc = "Tap when]==] },
		{ [==[{ icon = "move", desc = "Mark a normal]==], [==[{ icon = "compass", desc = "Mark a normal]==] },
		{ [==[{ icon = "clipboard", desc = "Copies a]==], [==[{ icon = "save", desc = "Copies a]==] },
	} },
	-- "Reload Interface" must come back through this overlay, not through another branch's build.
	{ name = "reload", edits = {
		{ [==["https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/test/rcu-module-sync/HubV2.native.lua"]==],
		  '"' .. SELF_URL .. '"' },
	} },
}

local function applyGroup(source, edits)
	for index, edit in ipairs(edits) do
		local first, last = string.find(source, edit[1], 1, true)
		if not first or string.find(source, edit[1], last + 1, true) then return nil, index end
		source = string.sub(source, 1, first - 1) .. edit[2] .. string.sub(source, last + 1)
	end
	return source
end

local source = game:HttpGet(BASE_URL)
for _, group in ipairs(GROUPS) do
	local patched, failed = applyGroup(source, group.edits)
	if patched then
		source = patched
		print("[BrawlEmpire RXRE] " .. group.name .. ": applied")
	else
		warn("[BrawlEmpire RXRE] " .. group.name .. ": skipped, anchor " .. failed .. " did not match")
	end
end
local chunk, problem = loadstring(source)
assert(chunk, problem)
return chunk()
