# Reproducible Hub V2 native builder. Run from the repository root with lupa==2.4 installed.
# Rebuild checkpoint: dashboard labels and Blox Fruits sidebar are part of the generated artifact.
import re
import subprocess
import lupa.lua54 as L

HUB = "c100df51d74668db9c612c4b731b62eb90e887e3"
HUB_V2 = "a27566029ac0e4462dfb959126370409a25f5191"
UI = "HEAD"
UBG = "651c2bd0d9c0937a2524b403e580b02ddeeb353c"

def show(ref, path):
    return subprocess.check_output(["git", "show", f"{ref}:{path}"]).decode().replace("\r\n", "\n")

def lua_long(value):
    for n in range(30):
        eq = "=" * n
        close = "]" + eq + "]"
        if close not in value:
            return "[" + eq + "[" + value + close
    raise RuntimeError("could not choose a safe Lua long-bracket delimiter")

def meta(source, key, default):
    # Display-only catalog data, read from the module source (the definition is at the end of the file).
    found = re.findall(r'\b' + key + r'\s*=\s*"([^"\n\\]+)"', source)
    return found[-1] if found else default

lua = L.LuaRuntime(unpack_returned_tuples=True)
extract_table = lua.eval("""function(block, name)
    return assert(load(block .. " return " .. name))()
end""")
apply_hub = lua.eval("""function(edits, source)
    for i, e in ipairs(edits) do
        local a, b = string.find(source, e[1], 1, true)
        assert(a and not string.find(source, e[1], b + 1, true), "Hub anchor " .. i .. " mismatch")
        local cut = a - 1 + #e[3]
        source = source:sub(1, cut) .. e[2] .. source:sub(cut + 1)
    end
    return source
end""")
def replace_once(source, old, new, label):
    count = source.count(old)
    assert count == 1, f"{label}: expected one anchor, found {count}"
    return source.replace(old, new, 1)

# Apply the exact 19 Hub V2 edits defined by the pinned HubV2.lua.
hub_loader = show(HUB_V2, "HubV2.lua")
hub_block = hub_loader[hub_loader.index("local EDITS = {"):hub_loader.index("\n\nlocal function reload")]
hub_edits = extract_table(hub_block, "EDITS")
assert len(hub_edits) == 19, "expected all 19 Hub V2 edits"
hub = apply_hub(hub_edits, show(HUB, "testhub.lua"))
# Map every legacy Lucide identifier used by the BF UI to an icon present in IconData.
# This keeps module validation and the PNG asset renderer on the same icon registry.
hub = replace_once(hub, 'hand = "user" }',
    'hand = "user", ["layout-dashboard"] = "compass", ["user-round"] = "user", '
    + '["waves"] = "wifi", ["box"] = "gem", ["target"] = "search", ["gauge"] = "activity", '
    + '["move"] = "compass", ["wind"] = "activity", ["sun"] = "zap", ["cloud"] = "globe", '
    + '["scroll-text"] = "info", ["skull"] = "crown", ["backpack"] = "gem", ["layers"] = "badge", '
    + '["award"] = "trophy", ["shopping-bag"] = "cart", ["webhook"] = "terminal", '
    + '["chart-no-axes-combined"] = "activity", ["bar-chart"] = "activity", ["lightbulb"] = "info", '
    + '["milestone"] = "trophy", ["coins"] = "gem", ["layout-dashboard"] = "compass" }',
    "map legacy Lucide identifiers to bundled PNG icons")
hub = hub.replace('-- "rebirth-champions-ultimate" -> "RCU" from the common first word of its tab names', "-- Module labels are derived from the common first word of their tab names.")
hub = replace_once(hub,
    '\t\t\t\tt.Build(inst.ctx, page)',
    '\t\t\t\tlocal tabOk, tabErr = xpcall(function() t.Build(inst.ctx, page) end, function(e)\n\t\t\t\t\tif debug and type(debug.traceback) == "function" then return debug.traceback(tostring(e), 2) end\n\t\t\t\t\treturn tostring(e)\n\t\t\t\tend)\n\t\t\t\tif not tabOk then warn("[BrawlEmpire][TabBuild] module=" .. tostring(id) .. " tab=" .. tostring(t.Name) .. " error=" .. tostring(tabErr)) end',
    "trace module tab build errors")

# Localized blocked-access presentation. The server remains the authority; this only maps explicit denial codes.
hub = replace_once(hub, 'local KNOWN = { ok = true, pending = true, invalid = true, expired = true, revoked = true, mismatch = true, rate_limited = true, bad_request = true, unavailable = true }',
    'local KNOWN = { ok = true, pending = true, invalid = true, expired = true, revoked = true, mismatch = true, blocked = true, hwid_invalid = true, hwid_mismatch = true, rate_limited = true, bad_request = true, unavailable = true }',
    "accept explicit blocked denial codes")
hub = replace_once(hub,
    'local STATES = {\n\t\tReady = { icon = "lock", color = "Accent", title = "ks.state.ready", detail = "ks.detail.ready" },',
    'Loc.add("en", { ["ks.state.blocked"] = "Access blocked", ["ks.detail.blocked"] = "Access to this key or device has been blocked.", ["ks.detail.hwid"] = "The device identity check failed.", ["sel.loading"] = "LOADING" })\n\tLoc.add("es", { ["ks.state.blocked"] = "Acceso bloqueado", ["ks.detail.blocked"] = "El acceso de esta clave o dispositivo fue bloqueado.", ["ks.detail.hwid"] = "Falló la verificación de identidad del dispositivo.", ["sel.loading"] = "CARGANDO" })\n\tlocal STATES = {\n\t\tBlocked = { icon = "lock", color = "Red", title = "ks.state.blocked", detail = "ks.detail.blocked" },\n\t\tReady = { icon = "lock", color = "Accent", title = "ks.state.ready", detail = "ks.detail.ready" },',
    "add localized blocked state")
hub = replace_once(hub,
    'net.FINAL = { expired = true, revoked = true, sessionrevoked = true, invalid = true, mismatch = true }',
    'net.FINAL = { expired = true, revoked = true, sessionrevoked = true, invalid = true, mismatch = true, blocked = true, hwid_invalid = true, hwid_mismatch = true }',
    "clear stored sessions for explicit device blocks")
hub = replace_once(hub,
    'local c = type(env.error) == "table" and env.error.code\n\t\tif c == "suspicious_bypass" then return "suspicious_bypass" end',
    'local c = type(env.error) == "table" and env.error.code\n\t\tif c == "suspicious_bypass" then return "suspicious_bypass" end\n\t\tif c == "blocked" or c == "hwid_invalid" or c == "hwid_mismatch" then return c end',
    "preserve explicit blocked reason codes")
hub = replace_once(hub,
    'invalid = { "InvalidKey", "ks.detail.invalid" }, mismatch = { "InvalidKey", "ks.detail.mismatch" }, revoked = { "InvalidKey", "ks.detail.revoked" }, sessionrevoked = { "ConnectionError", "ks.detail.sessionrevoked" },',
    'invalid = { "InvalidKey", "ks.detail.invalid" }, mismatch = { "Blocked", "ks.detail.mismatch" }, revoked = { "Blocked", "ks.detail.revoked" }, blocked = { "Blocked", "ks.detail.blocked" }, hwid_invalid = { "Blocked", "ks.detail.hwid" }, hwid_mismatch = { "Blocked", "ks.detail.hwid" }, sessionrevoked = { "ConnectionError", "ks.detail.sessionrevoked" },',
    "map explicit server denials to blocked card")
hub = replace_once(hub,
    'notify(STATES[v[1]].title, v[2], v[1] == "InvalidKey" and "Error" or "Warning")',
    'notify(STATES[v[1]].title, v[2], (v[1] == "InvalidKey" or v[1] == "Blocked") and "Error" or "Warning")',
    "blocked state uses error notification severity")
hub = replace_once(hub, 'label(center, "LOADING", 10,', 'label(center, T("sel.loading"), 10,', "localize selector loading caption")
hub = replace_once(hub,
    'if failure == "revoked" then failure = "sessionrevoked" end',
    '-- Keep an explicit key revocation distinct from a transient saved-session failure.',
    "preserve explicit key revocation state")
hub = replace_once(hub,
    'loadButton.Text = chosen and (chosen.Compat == "error" and "RETRY" or chosen.Compat == "locked" and "LOCKED" or "LOAD") or "LOAD"',
    'loadButton.Text = chosen and (chosen.Compat == "error" and T("hub2.retry") or chosen.Compat == "locked" and T("hub2.locked") or T("hub2.load")) or T("hub2.load")',
    "localize selector load button")

# Compact selector refinement: keep the existing Core.Modules selection/load flow.
# Keep the preload progress label, but never show presence failure text.
render_start = hub.index("renderModal = function()")
status_start = hub.index("if presenceStatusLabel and", render_start)
status_end = hub.index("\n\t\tclear(modalList)", status_start)
hub = hub[:status_start] + hub[status_end + 1:]
refresh_start = hub.index("local function refreshPresenceStatus()")
refresh_end = hub.index("\n\t\tend", refresh_start) + len("\n\t\tend")
hub = hub[:refresh_start] + '''local function refreshPresenceStatus()
\t\t\tif not presenceStatusLabel or not presenceStatusLabel.Parent then return end
\t\t\tpresenceStatusLabel.Visible = false
\t\tend''' + hub[refresh_end:]
hub = replace_once(hub, 'pcall(presence.fetchCounts); refreshPresenceStatus()', 'pcall(presence.fetchCounts)', "remove obsolete presence status refresh")
hub = replace_once(hub, 'local rowHeight, rowGap = 86, 8', 'local rowHeight, rowGap = 68, 6', "compact selector sizing")
hub = replace_once(hub, 'local card = box(modalList, UDim2.new(1, -8, 0, 86), nil, C.Second, { BackgroundTransparency = 0.24 })',
    'local card = box(modalList, UDim2.new(1, -8, 0, 68), nil, C.Second, { BackgroundTransparency = 0.24 })', "compact selector row")
hub = replace_once(hub,
    'local accent = new("Frame", { Size = UDim2.new(0, 3, 1, -24), Position = UDim2.fromOffset(0, 12),',
    'local accent = new("Frame", { Size = UDim2.new(0, 3, 1, -18), Position = UDim2.fromOffset(0, 9),',
    "compact selector accent")
hub = replace_once(hub,
    'local thumb = new("ImageLabel", { Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(12, 8), BackgroundColor3 = C.Panel,',
    'local thumb = new("ImageLabel", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(10, 12), BackgroundColor3 = C.Panel,',
    "compact selector thumbnail")
hub = replace_once(hub,
    'local title = label(card, it.Name, 13, UDim2.new(1, -218, 0, 22), UDim2.new(0, 82, 0.5, -15), C.Text, true)',
    'local title = label(card, it.Name, 12, UDim2.new(1, -180, 0, 20), UDim2.fromOffset(64, 7), C.Text, true)',
    "compact selector title")
hub = replace_once(hub,
    'local sub = label(card, "v" .. tostring(it.Version) .. "  ·  " .. T("tier." .. it.Tier), 8,\n\t\t\t\tUDim2.new(1, -218, 0, 15), UDim2.new(0, 82, 0.5, 10), C.Muted)',
    'local sub = label(card, "v" .. tostring(it.Version) .. "  ·  " .. T("tier." .. it.Tier), 8,\n\t\t\t\tUDim2.new(1, -180, 0, 14), UDim2.fromOffset(64, 28), C.Muted)',
    "compact selector subtitle")
hub = replace_once(hub,
    'local gameCounts = gameId and presence.games[it.Id]\n\t\t\tlocal rawOnline = gameCounts and gameCounts[tostring(gameId)] or (not gameId and presence.counts[it.Id])\n\t\t\tlocal online = tonumber(rawOnline) or 0\n\t\t\ticon(card, "users", 11, UDim2.fromOffset(12, 72), online > 0 and C.Green or C.Muted)\n\t\t\tlocal onlineText = label(card, not presence.loaded and "..." or (tostring(online) .. " ONLINE"), 8,\n\t\t\t\tUDim2.fromOffset(84, 12), UDim2.fromOffset(26, 71), online > 0 and C.Green or C.Muted, true)\n\t\t\tonlineText.TextXAlignment, onlineText.TextTruncate = Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd',
    'local gameCounts = presence.games[it.Id]\n\t\t\tlocal rawOnline = gameCounts and gameCounts[tostring(gameId)] or presence.counts[it.Id]\n\t\t\tif type(rawOnline) == "table" then rawOnline = rawOnline[tostring(gameId)] or rawOnline.count end\n\t\t\tlocal online = math.max(0, math.floor(tonumber(rawOnline) or 0))\n\t\t\ticon(card, "user", 12, UDim2.fromOffset(64, 49), C.Green)\n\t\t\tlocal onlineText = label(card, tostring(online), 10, UDim2.fromOffset(38, 16), UDim2.fromOffset(82, 46), C.Green, true)\n\t\t\tonlineText.TextXAlignment = Enum.TextXAlignment.Left',
    "presence count compact fallback")
hub = replace_once(hub,
    'local statusPill = box(card, UDim2.fromOffset(102, 22), UDim2.new(1, -112, 0.5, -11), C.Panel, { BackgroundTransparency = 0.16 })',
    'local statusPill = box(card, UDim2.fromOffset(96, 20), UDim2.new(1, -106, 0.5, -10), C.Panel, { BackgroundTransparency = 0.16 })',
    "compact compatibility badge")
hub = replace_once(hub,
    'local status = label(statusPill, T("status." .. it.Compat), 8, UDim2.new(1, -27, 1, 0), UDim2.fromOffset(24, 0), stColor, true)',
    'local here = table.find(it.GameIds, game.GameId) ~= nil or table.find(it.PlaceIds, game.PlaceId) ~= nil\n\t\t\tlocal badgeText = here and T("status." .. it.Compat) or T("hub2.elsewhere")\n\t\t\tlocal badgeColor = here and stColor or C.Muted\n\t\t\tlocal status = label(statusPill, badgeText, 8, UDim2.new(1, -27, 1, 0), UDim2.fromOffset(24, 0), badgeColor, true)',
    "explicit other-game badge")
hub = replace_once(hub,
    'local function runCardTransition(card, thumb, action, operation)\n\t\tif loadBusy or not card or not thumb then return end\n\t\tloadBusy = true',
    'local function runCardTransition(card, thumb, action, operation)\n\t\tif loadBusy or not card or not thumb then return end\n\t\tif Settings.Animations == false then\n\t\t\tloadBusy = true\n\t\t\tlocal ok, result = pcall(operation)\n\t\t\tloadBusy = false\n\t\t\tif ok and result then\n\t\t\t\tif modal then closeModal() end\n\t\t\t\tmain.Visible = true\n\t\t\t\tM.open(card:GetAttribute("ModuleId"))\n\t\t\telse\n\t\t\t\tif not ok then warn("[Brawl Empire] Selector load failed:", result) end\n\t\t\t\trenderModal()\n\t\t\tend\n\t\t\treturn\n\t\tend\n\t\tloadBusy = true',
    "respect animation setting")
hub = replace_once(hub,
    'TweenService:Create(card, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.24 }):Play()',
    'if Settings.Animations ~= false then\n\t\t\t\tTweenService:Create(card, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.24 }):Play()\n\t\t\telse\n\t\t\t\tcard.BackgroundTransparency = 0.24\n\t\t\tend',
    "respect selector row animation setting")
hub = hub.replace("local install, reload = ...", "local install, reload = HubUI.install, HubUI.reload")
assert hub.count("local install, reload = HubUI.install, HubUI.reload") == 1

# Startup asset barrier: preload all existing UI images and both official game icons
# while the original loading screen is still visible, before Select a Game is opened.
hub = replace_once(hub,
    '''local function runBoot()
\t\tif not KS.onFinish then return end
\t\tlocal ok, err = pcall(KS.onFinish)
\t\tif not ok then warn("[BrawlEmpire] carga de modulos: " .. tostring(err)) end
\tend''',
    '''local function preloadStartupAssets(u)
\t\tif not (u and u.loadText and u.loadFill) then return end
\t\tlocal assets, seen, official = {}, {}, {}
\t\tlocal officialUris = {
\t\t\t["rbxthumb://type=GameIcon&id=994732206&w=150&h=150"] = true,
\t\t\t["rbxthumb://type=GameIcon&id=4730278139&w=150&h=150"] = true,
\t\t}
\t\tlocal function add(object, isOfficial)
\t\t\tlocal image = object.Image
\t\t\tif type(image) ~= "string" or image == "" then return end
\t\t\tif isOfficial then
\t\t\t\ttable.insert(official, object)
\t\t\t\treturn
\t\t\tend
\t\t\tlocal target = seen[image]
\t\t\tif not target then
\t\t\t\tseen[image] = object
\t\t\t\ttarget = object
\t\t\t\ttable.insert(assets, object)
\t\t\tend
\t\tend
\t\tfor _, object in ipairs(gui:GetDescendants()) do
\t\t\tif (object:IsA("ImageLabel") or object:IsA("ImageButton")) and not officialUris[object.Image] then add(object, false) end
\t\tend
\t\t-- These are the exact same official Roblox GameIcon URIs used by SelectorCard.
\t\tfor _, gameId in ipairs({ 994732206, 4730278139 }) do
\t\t\tlocal thumb = Instance.new("ImageLabel")
\t\t\tthumb.Name = "BEStartupOfficialGameIcon"
\t\t\tthumb.Size = UDim2.fromOffset(1, 1)
\t\t\tthumb.BackgroundTransparency = 1
\t\t\tthumb.Visible = false
\t\t\tthumb.Image = "rbxthumb://type=GameIcon&id=" .. tostring(gameId) .. "&w=150&h=150"
\t\t\tthumb.Parent = gui
\t\t\tadd(thumb, true)
\t\tend
\t\tlocal total = #assets
\t\tif total == 0 then return end
\t\tlocal function setProgress(labelText, completed, count)
\t\t\tu.loadText.Text = labelText .. " (" .. tostring(math.min(completed, count)) .. "/" .. tostring(count) .. ")"
\t\t\tu.loadText.TextTransparency = 0
\t\t\tlocal fraction = count > 0 and math.clamp(completed / count, 0, 1) or 1
\t\t\tu.loadFill.Size = UDim2.new(0.8 + fraction * 0.19, 0, 1, 0)
\t\tend
\t\tlocal function preload(batch, labelText)
\t\t\tlocal completed = 0
\t\t\tsetProgress(labelText, 0, #batch)
\t\t\tlocal ok, err = pcall(function()
\t\t\t\tContentProvider:PreloadAsync(batch, function()
\t\t\t\t\tcompleted += 1
\t\t\t\t\tsetProgress(labelText, completed, #batch)
\t\t\t\tend)
\t\t\tend)
\t\t\tif not ok then warn("[BrawlEmpire][Assets] PreloadAsync failed: " .. tostring(err)) end
\t\t\treturn ok
\t\tend
\t\tpreload(assets, "Downloading assets")
\t\tlocal function loaded(object)
\t\t\tlocal ok, value = pcall(function() return object.IsLoaded end)
\t\t\treturn ok and value == true
\t\tend
\t\t-- Retry ordinary UI images twice; a failed optional decoration must not deadlock startup.
\t\tfor attempt = 1, 2 do
\t\t\tlocal pending = {}
\t\t\tfor _, object in ipairs(assets) do if not loaded(object) then table.insert(pending, object) end end
\t\t\tif #pending == 0 then break end
\t\t\tpreload(pending, "Retrying assets")
\t\t\tif attempt < 2 then task.wait(0.35) end
\t\tend
\t\t-- Give Roblox thumbnails a short, strict window. Never hold startup indefinitely.
\t\tlocal pending = {}
\t\tfor _, object in ipairs(official) do if not loaded(object) then table.insert(pending, object) end end
\t\tif #pending > 0 then
\t\t\tlocal startedAt, deadline = os.clock(), os.clock() + 10
\t\t\tlocal finished = false
\t\t\ttask.spawn(function()
\t\t\t\tlocal ok, err = pcall(function()
\t\t\t\t\tContentProvider:PreloadAsync(pending, function()
\t\t\t\t\t\tlocal done = 0
\t\t\t\t\t\tfor _, object in ipairs(official) do if loaded(object) then done += 1 end end
\t\t\t\t\t\tsetProgress("Downloading game icons", done, #official)
\t\t\t\t\tend)
\t\t\t\tend)
\t\t\t\tif not ok then warn("[BrawlEmpire][Assets] Official icon preload failed: " .. tostring(err)) end
\t\t\t\tfinished = true
\t\t\tend)
\t\t\twhile not Core.closed and not finished and os.clock() < deadline do
\t\t\t\tlocal done = 0
\t\t\t\tfor _, object in ipairs(official) do if loaded(object) then done += 1 end end
\t\t\t\tsetProgress("Downloading game icons", done, #official)
\t\t\t\ttask.wait(0.15)
\t\t\tend
\t\t\tlocal done = 0
\t\t\tfor _, object in ipairs(official) do if loaded(object) then done += 1 end end
\t\t\tif done < #official then
\t\t\t\twarn("[BrawlEmpire][Assets] Game icon preload timed out after " .. tostring(math.floor(os.clock() - startedAt)) .. "s; continuing startup.")
\t\t\tend
\t\tend
\t\tfor _, object in ipairs(official) do
\t\t\tif object and object.Parent and object.Name == "BEStartupOfficialGameIcon" then object:Destroy() end
\t\tend
\t\tif not Core.closed then
\t\t\tu.loadText.Text = "Assets ready"
\t\t\tu.loadFill.Size = UDim2.new(0.99, 0, 1, 0)
\t\tend
\tend
\tlocal function runBoot()
\t\tif not KS.onFinish then return end
\t\tlocal ok, err = pcall(KS.onFinish)
\t\tif not ok then warn("[BrawlEmpire] carga de modulos: " .. tostring(err)) end
\t\tpreloadStartupAssets(ui)
\tend''',
    "preload startup assets before selector reveal")
hub = replace_once(hub,
    '''\t\t-- Precarga real: recursos de imagen ya instanciados (incluye iconos), miniaturas y arte del tema.
\t\ttask.spawn(function()
\t\t\tlocal assets, seen = {}, {}
\t\t\tfor _, object in ipairs(gui:GetDescendants()) do
\t\t\t\tif (object:IsA("ImageLabel") or object:IsA("ImageButton")) and object.Image ~= "" and not seen[object.Image] then
\t\t\t\t\tseen[object.Image] = true
\t\t\t\t\ttable.insert(assets, object)
\t\t\t\tend
\t\t\tend
\t\t\tif #assets == 0 then refreshPresenceStatus() return end
\t\t\tlocal completed = 0
\t\t\tif presenceStatusLabel and presenceStatusLabel.Parent then
\t\t\t\tpresenceStatusLabel:SetAttribute("Preloading", true)
\t\t\t\tpresenceStatusLabel.Visible = true
\t\t\t\tpresenceStatusLabel.Text = "Loading assets (0/" .. #assets .. ")..."
\t\t\tend
\t\t\tpcall(function()
\t\t\t\tContentProvider:PreloadAsync(assets, function()
\t\t\t\t\tcompleted += 1
\t\t\t\t\tif presenceStatusLabel and presenceStatusLabel.Parent then
\t\t\t\t\t\tpresenceStatusLabel.Text = "Loading assets (" .. math.min(completed, #assets) .. "/" .. #assets .. ")..."
\t\t\t\t\tend
\t\t\t\tend)
\t\t\tend)
\t\t\tif presenceStatusLabel and presenceStatusLabel.Parent then presenceStatusLabel:SetAttribute("Preloading", false) end
\t\t\trefreshPresenceStatus()
\t\tend)''',
    "",
    "remove late selector-time asset preload")
hub = replace_once(hub,
    '''\tfunction KS.gate(onFinish) KS.gating, KS.onFinish, KS.trace = true, onFinish, {} end
\tfunction KS.finish()''',
    '''\tfunction KS.gate(onFinish) KS.gating, KS.onFinish, KS.trace = true, onFinish, {} end
\tfunction KS.startup(onFinish)
\t\tif not ui then
\t\t\tlocal ok, err = pcall(build)
\t\t\tif not ok then warn("[BrawlEmpire] startup loading UI failed: " .. tostring(err)) end
\t\tend
\t\tif not ui then
\t\t\tlocal ok, err = pcall(onFinish)
\t\t\tif not ok then warn("[BrawlEmpire] startup module boot failed: " .. tostring(err)) end
\t\t\treveal()
\t\t\treturn
\t\tend
\t\tlayout()
\t\tKS.gating, KS.onFinish, KS.trace, KS.visible = true, onFinish, {}, true
\t\tui.layer.Visible, ui.win.Visible, ui.load.Visible = true, true, false
\t\tKS.finish()
\tend
\tfunction KS.finish()''',
    "show the existing loading screen for returning Premium users")
hub = replace_once(hub,
    '''else
\tbootModulesWhenReady() -- espera el registro RCU antes de cargar los modulos compatibles
\tmain.Visible = false
\tnotify("Brawl Empire", "notify.loaded", "Success")
\ttask.defer(function()
\t\tif not Core.closed and Core.Selector and Core.Selector.open then Core.Selector.open() end
\tend)
end''',
    '''else
\tmain.Visible = false
\tCore.KeySystem.startup(bootModulesWhenReady) -- same loading screen and asset barrier for Premium sessions
end''',
    "route Premium startup through the same asset loading barrier")

# Embed the Blox Fruits module from this TEST branch; UBG remains pinned and unchanged.
bf = show("HEAD", "Modules/BF.module.lua")
assert "blox-fruits" in bf, "checked-out BF module is missing its registration"
assert "994732206" in bf, "Blox Fruits universe registration missing"
# UI contract: integrated combat helpers must never become independent controls.
for forbidden in (
    'ui.toggle(left, "Fast Attack"',
    'ui.toggle(left, "Bring Mob"',
    'ui.toggle(left, "Bring Boss"',
    'ui.toggle(utilities, "Fast Attack"',
    'ui.toggle(utilities, "Bring Mob"',
    'ui.toggle(utilities, "Bring Boss"',
):
    assert forbidden not in bf, "forbidden standalone combat control: " + forbidden
assert 'ui.toggle(left, "Auto Boss"' in bf, "Auto Boss control missing"
assert 'ui.toggle(utilities, "Boss Hop"' in bf and ', "refresh")' in bf, "Boss Hop icon missing"
ubg = show(UBG, "Modules/UntitledBoxing.module.lua")

# Fail the build if an embedded module file is missing its Core registration contract.
for module_name, source in (("Blox Fruits", bf), ("Untitled Boxing Game", ubg)):
    assert re.search(r"Core\.Modules\.register\s*\(\s*definition\s*\)", source), (
        f"{module_name} does not call Core.Modules.register(definition)"
    )
    assert re.search(r"\breturn\s+true\s*$", source), (
        f"{module_name} does not return true after registration"
    )

# Register embedded modules directly. Registration completes before Core.Modules.boot().
# Every module appears in the selector; on another game only a metadata stub is registered
# and the module source is never compiled or executed.
module_block = """-- EMBEDDED MODULE REGISTRATION (Hub V2 native build)
local modulesReady = false
local function errorTrace(err)
    local message = tostring(err)
    if debug and type(debug.traceback) == "function" then
        local ok, trace = pcall(debug.traceback, message, 2)
        if ok then return trace end
    end
    return message
end
local function registerEmbeddedModules()
    local env = (getgenv and getgenv()) or _G
    local Core = env.BrawlEmpire
    assert(type(Core) == "table", "Core global unavailable: getgenv().BrawlEmpire is not a table")
    assert(type(Core.API) == "number" and Core.API >= 1, "Core API unavailable or unsupported")
    assert(type(Core.Modules) == "table" and type(Core.Modules.register) == "function", "Core.Modules.register unavailable")
    local registered, skipped, failed = 0, 0, 0
    local errors = {}
    local function register(id, name, version, tier, gameId, placeIds, source, sourcePath)
        local matches = game.GameId == gameId or table.find(placeIds, game.PlaceId) ~= nil
        local stage = "match"
        local ok, reason = xpcall(function()
            if type(source) ~= "string" or #source < 100 then
                stage = "source validation"
                error("embedded source missing or too short (" .. tostring(type(source)) .. ", " .. tostring(type(source) == "string" and #source or 0) .. " bytes)")
            end
            if not matches then
                stage = "metadata registration"
                local done, why = Core.Modules.register({
                    Id = id, Name = name, Version = version, Api = 1, Tier = tier,
                    GameIds = { gameId }, PlaceIds = placeIds, Icon = "activity", Defaults = {},
                    Tabs = { { Name = name, Icon = "activity", Build = function() end } },
                })
                if not done then error(tostring(why or "Core.Modules.register returned false")) end
            else
                stage = "module compilation"
                local chunk, compileError = loadstring(source)
                if type(chunk) ~= "function" then
                    error("loadstring failed for " .. sourcePath .. ": " .. tostring(compileError or "no compiled function"))
                end
                stage = "module execution"
                local loaded, detail = chunk()
                if loaded ~= true then
                    error("module chunk returned " .. tostring(loaded) .. " (" .. type(loaded) .. "): " .. tostring(detail or "expected true"))
                end
            end
            stage = "registry verification"
            if type(Core.Modules.registry) ~= "table" or not Core.Modules.registry[id] then
                error("registration call completed but Core.Modules.registry['" .. id .. "'] is missing")
            end
        end, errorTrace)
        if not ok then
            failed += 1
            local detail = tostring(reason)
            table.insert(errors, { id = id, name = name, stage = stage, detail = detail })
            warn("[Brawl Empire][ModuleLoader] id=" .. id .. " name=" .. name
                .. " stage=" .. stage .. " source=" .. sourcePath
                .. " gameId=" .. tostring(game.GameId) .. " placeId=" .. tostring(game.PlaceId)
                .. " sourceBytes=" .. tostring(type(source) == "string" and #source or 0)
                .. " error=" .. detail)
        elseif matches then
            registered += 1
            print("[Brawl Empire][ModuleLoader] registered id=" .. id .. " source=" .. sourcePath)
        else
            skipped += 1
            print("[Brawl Empire][ModuleLoader] metadata registered id=" .. id .. " (current game incompatible)")
        end
    end
    register("blox-fruits", "Blox Fruits", "__BF_VERSION__", "__BF_TIER__", 994732206, { 2753915549, 4442272183, 7449423635, 85211729168715, 113741252407134, 114279672983750, 79091703265657, 100117331123089 }, __BF_SOURCE__, "Modules/BF.module.lua")
    register("untitled-boxing-game", "Untitled Boxing Game", "__UBG_VERSION__", "__UBG_TIER__", 4730278139, { 13621938427 }, __UBG_SOURCE__, "Modules/UntitledBoxing.module.lua")
    return { registered = registered, skipped = skipped, failed = failed, errors = errors }
end
local function bootModulesWhenReady()
    while not modulesReady and not Core.closed do task.wait() end
    if not Core.closed then Core.Modules.boot() end
end
task.spawn(function()
    local ok, summary = xpcall(registerEmbeddedModules, errorTrace)
    if not ok then
        local detail = tostring(summary)
        warn("[Brawl Empire][ModuleLoader] bootstrap failed stage=Core initialization error=" .. detail)
        notify("Modules", "Core registration failed: " .. string.sub(detail, 1, 180), "Error", 12)
    elseif summary.failed > 0 then
        local first = summary.errors[1]
        local brief = first.name .. " / " .. first.stage .. ": " .. string.sub(first.detail, 1, 150)
        warn("[Brawl Empire][ModuleLoader] summary registered=" .. summary.registered
            .. " skipped=" .. summary.skipped .. " failed=" .. summary.failed)
        notify("Modules", brief, "Warning", 12)
    elseif summary.registered + summary.skipped == 0 then
        warn("[Brawl Empire][ModuleLoader] no module entries were processed")
        notify("Modules", "No module entries were processed. Check F9 console.", "Warning", 12)
    else
        print("[Brawl Empire][ModuleLoader] success registered=" .. summary.registered .. " skipped=" .. summary.skipped)
    end
    modulesReady = true
end)
"""
for prefix, source in (("BF", bf), ("UBG", ubg)):
    version, tier = meta(source, "Version", "?"), meta(source, "Tier", "free")
    print(f"{prefix} catalog: version {version}, tier {tier}")
    module_block = module_block.replace(f"__{prefix}_VERSION__", version).replace(f"__{prefix}_TIER__", tier)
module_block = module_block.replace("__BF_SOURCE__", lua_long(bf)).replace("__UBG_SOURCE__", lua_long(ubg))
marker = "-- UNIVERSAL MODULE LOADER (TEST):"
start = hub.index(marker)
end = hub.index('\nshowTab("Home")', start)
hub = hub[:start] + module_block + hub[end + 1:]

out = ["-- BRAWL EMPIRE | Hub V2 native standalone build\n-- Generated by tools/build_hubv2.py. Do not edit this artifact directly.\nlocal HubUI = {}\ndo\n"]
for name in ("Shell", "Polish", "Panels"):
    ui_source = show(UI, f"Modules/UI/{name}.lua")
    # This comment described the old loader architecture; in the native build the gate is embedded.
    ui_source = ui_source.replace("Key System gating stay in testhub.lua.", "Key System gating stay in the embedded hub body.")
    out.append(f"local {name.lower()} = (function()\n{ui_source}\nend)()\n")
out.append("""function HubUI.install(api)
    shell(api)
    polish(api)
    panels(api)
end
function HubUI.reload(destroy)
    destroy()
    task.defer(function()
        local url = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/test/startup-asset-preload/HubV2.native.lua"
        local chunk, problem = loadstring(game:HttpGet(url))
        assert(chunk, problem)
        chunk()
    end)
end
end
""")
artifact = "".join(out) + hub
for forbidden in ("testhub.lua", "Universal.loader.lua", "UntitledBoxing.loader.lua"):
    assert forbidden not in artifact, "legacy runtime reference remains: " + forbidden
assert artifact.count("local modulesReady = false") == 1
assert artifact.count("Core.Modules.boot()") == 1
assert "rebirth-champions-ultimate" not in artifact
assert "74260430392611" not in artifact
open("HubV2.native.lua", "w", newline="\n").write(artifact)
print(f"Generated HubV2.native.lua ({len(artifact)} chars); {len(hub_edits)} Hub edits; embedded active-branch BF module and pinned UBG module.")
