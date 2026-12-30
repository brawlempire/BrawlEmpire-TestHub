-- BRAWL EMPIRE | Hub V2 + RXRE compatibility overlay (TEST)
-- Loads the pinned Hub V2 build and applies exact, all-or-nothing text edits per group.
-- The pinned artifact uses the current Linkvertise provider registration and TEST API endpoint.
local REPO = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/"
local BASE_URL = REPO .. "b7751d4da14cc772364559d2072c7408a321c7c2/HubV2.native.lua"
local SELF_URL = REPO .. "test/hub-device-identity/HubV2.rxre.lua"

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

-- Per-install secret: 32 random bytes from the executor's crypt library, kept in a file and never printed.
-- Without files or crypt.generatebytes nothing is sent and the backend falls back to the IP fingerprint.
local DEVICE = [==[	function net.device()
		local file = "BrawlEmpire_device.txt"
		if type(readfile) ~= "function" or type(writefile) ~= "function" then return nil end
		local function read()
			local ok, s = pcall(readfile, file)
			if ok and type(s) == "string" and #s == 44 and s:match("^[%w+/]+=$") then return s end
			return nil
		end
		local saved = read()
		if saved then return saved end
		if type(isfile) == "function" then
			local ok, exists = pcall(isfile, file)
			if ok and exists and not pcall(readfile, file) then return nil end -- unreadable: never overwrite it
		end
		local generate = type(crypt) == "table" and crypt.generatebytes
		if type(generate) ~= "function" then return nil end
		local ok, s = pcall(generate, 32)
		if not ok or type(s) ~= "string" then return nil end
		pcall(writefile, file, s)
		return read() -- sent only if it really persisted
	end
	function net.create(my, id) -- POST /v1/session
		local env, code = net.call("POST", "/v1/session", { provider = id, userId = player.UserId, placeId = game.PlaceId, coreVersion = Config.Version, deviceSecret = net.device() })
]==]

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
	-- Device identity and its privacy notice live in ONE group: the secret is never sent without the notice.
	{ name = "identity", edits = {
		{ [==[	function net.create(my, id) -- POST /v1/session
		local env, code = net.call("POST", "/v1/session", { provider = id, userId = player.UserId, placeId = game.PlaceId, coreVersion = Config.Version })
]==], DEVICE },
		{ [==[["ks.privacy"] = "El proveedor seleccionado procesa los datos necesarios para verificar la visita y prevenir abusos. No se recopilan HWID ni datos del executor. El token de sesión se guarda en este dispositivo.",]==],
		  [==[["ks.privacy"] = "El servicio de keys recibe tu ID de usuario de Roblox, el ID del juego, la versión del Hub, tu IP y, si el executor lo permite, un identificador secreto aleatorio de esta instalación. De la IP y del identificador solo almacena huellas HMAC, no los originales, para reutilizar tu key, reconocer la instalación y limitar abusos. La limpieza no tiene horario fijo: los contadores de límites por IP se conservan al menos 1 día; las huellas en las sesiones, al menos 7 días (unos 8 tras verificar, con keys de 24 h); la huella de instalación de una key, al menos 7 días después de que expire. El proveedor elegido trata datos según su propia política. El servicio no almacena ningún ID de hardware. El token de sesión y el identificador se guardan en este dispositivo.",]==] },
		{ [==[["ks.privacy"] = "The selected provider processes the data needed to verify the visit and prevent abuse. No HWID or executor data is collected. The session token stays on this device.",]==],
		  [==[["ks.privacy"] = "The key service receives your Roblox user ID, place ID, Hub version, IP address and, if your executor supports it, a random secret install ID. It stores only HMAC fingerprints of the IP and install ID, not the originals, to reuse your key, recognise this install and limit abuse. Cleanup has no fixed schedule: IP limit counters are kept at least 1 day; fingerprints in sessions at least 7 days (about 8 after verification, with 24 h keys); a key's install fingerprint at least 7 days after the key expires. The provider you choose processes data under its own policy. The service does not store a hardware ID. The session token and install ID are saved on this device.",]==] },
		{ [==[local pv = label(u.right, "ks.privacy", 8, UDim2.new(1, -6, 0, 48), nil, C.Muted)]==],
		  [==[local pv = label(u.right, "ks.privacy", 8, UDim2.new(1, -6, 0, 128), nil, C.Muted)
		pv.LayoutOrder = 1 -- long text: below the buttons in the scrolling column]==] },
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
