# Reproducible Hub V2 native builder. Run from the repository root with lupa==2.4 installed.
import re
import subprocess
import lupa.lua54 as L

HUB = "c100df51d74668db9c612c4b731b62eb90e887e3"
HUB_V2 = "a27566029ac0e4462dfb959126370409a25f5191"
UI = "62a1d02907bc704c00fab405eee68458021939c6"
RCU_BASE = "cc6f27b82f7b88d17f5df6df777ff9ac6ee3726b"
RCU_OVERLAY = "b95d9af1490ffe5acf23bc21374b277c11288ced"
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
extract_rcu = lua.eval("""function(block)
    return assert(load(block .. " return NEW_ACTIVATE, EDITS"))()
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
apply_rcu = lua.eval("""function(source, activate, edits)
    local a = "function MapNav.activate(info, mapController, mapId)"
    local b = "function MapNav.highlight(info)"
    local first = assert(string.find(source, a, 1, true), "RCU MapNav.activate missing")
    local last = assert(string.find(source, b, 1, true), "RCU MapNav.highlight missing")
    assert(string.find(source, a, first + 1, true) == nil, "RCU activate anchor not unique")
    assert(string.find(source, b, last + 1, true) == nil, "RCU highlight anchor not unique")
    assert(last > first and string.find(string.sub(source, first, last - 1), "click:Activate()", 1, true),
        "unexpected RCU base implementation")
    source = string.sub(source, 1, first - 1) .. activate .. string.sub(source, last)
    for i, e in ipairs(edits) do
        local x, y = string.find(source, e[1], 1, true)
        assert(x and not string.find(source, e[1], y + 1, true), "RCU overlay edit " .. i .. " mismatch")
        source = string.sub(source, 1, x - 1) .. e[2] .. string.sub(source, y + 1)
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

# Linkvertise shares the existing provider selector and Premium session flow; only its provider ID differs.
hub = replace_once(hub,
    '["ks.prov.lootlabs"] = "LootLabs", ["ks.prov.lootlabs.desc"] = "Completa las tareas y recibe tu clave",',
    '["ks.prov.lootlabs"] = "LootLabs", ["ks.prov.lootlabs.desc"] = "Completa las tareas y recibe tu clave", ["ks.prov.linkvertise"] = "Linkvertise", ["ks.prov.linkvertise.desc"] = "Completa las tareas y recibe tu clave Premium",',
    "add Spanish Linkvertise provider label")
hub = replace_once(hub,
    '["ks.prov.lootlabs"] = "LootLabs", ["ks.prov.lootlabs.desc"] = "Complete the tasks and get your key",',
    '["ks.prov.lootlabs"] = "LootLabs", ["ks.prov.lootlabs.desc"] = "Complete the tasks and get your key", ["ks.prov.linkvertise"] = "Linkvertise", ["ks.prov.linkvertise.desc"] = "Complete the tasks and get your Premium key",',
    "add English Linkvertise provider label")
hub = replace_once(hub,
    '["ks.detail.expired"] = "La clave caducó. Pulsa Obtener clave y genera otra con LootLabs.",',
    '["ks.detail.expired"] = "La clave caducó. Pulsa Obtener clave y genera otra con LootLabs o Linkvertise.",',
    "update Spanish provider expiry guidance")
hub = replace_once(hub,
    '["ks.detail.expired"] = "The key has expired. Press Get Key and get a new one with LootLabs.",',
    '["ks.detail.expired"] = "The key has expired. Press Get Key and get a new one with LootLabs or Linkvertise.",',
    "update English provider expiry guidance")
hub = replace_once(hub,
    '["ks.privacy"] = "La IP de conexión se compara con la que reporta LootLabs para prevenir bypass; solo se conserva una huella HMAC, nunca la IP en claro. No se recopilan HWID ni datos del executor. El token de sesión se guarda en este dispositivo.",',
    '["ks.privacy"] = "La verificación se realiza en el servidor: LootLabs confirma tareas mediante postback y Linkvertise valida hashes de un solo uso. No se recopilan HWID ni datos del executor. El token de sesión se guarda en este dispositivo.",',
    "update Spanish provider privacy explanation")
hub = replace_once(hub,
    '["ks.privacy"] = "Your connection IP is compared with the IP reported by LootLabs to prevent bypass; only an HMAC fingerprint is stored, never the raw IP. No HWID or executor data is collected. The session token stays on this device.",',
    '["ks.privacy"] = "Verification is server-side: LootLabs confirms tasks through postbacks and Linkvertise validates one-time hashes. No HWID or executor data is collected. The session token stays on this device.",',
    "update English provider privacy explanation")
hub = replace_once(hub,
    'Providers.register({ id = "LootLabs", name = "ks.prov.lootlabs", desc = "ks.prov.lootlabs.desc", badge = "LL" })',
    'Providers.register({ id = "LootLabs", name = "ks.prov.lootlabs", desc = "ks.prov.lootlabs.desc", badge = "LL" })\n\tProviders.register({ id = "Linkvertise", name = "ks.prov.linkvertise", desc = "ks.prov.linkvertise.desc", badge = "LV" })',
    "register Linkvertise in native provider selector")

# Fold the exact runtime RCU overlay into the pinned RCU base at build time.
rcu_loader = show(RCU_OVERLAY, "Modules/RCU.loader.lua")
start = rcu_loader.index("local NEW_ACTIVATE = ") + len("local NEW_ACTIVATE = ")
end = rcu_loader.index("\n\nlocal EDITS = {", start)
edits_start = end + 2
edits_end = rcu_loader.index("\n\nlocal function applyOverlay", edits_start)
rcu_block_start = rcu_loader.index("local NEW_ACTIVATE = ")
rcu_block = rcu_loader[rcu_block_start:edits_end]
activate, rcu_edits = extract_rcu(rcu_block)
rcu = apply_rcu(show(RCU_BASE, "Modules/RCU.module.lua"), activate, rcu_edits)
assert len(rcu_edits) == 13, "expected all 13 exact RCU overlay edits"
ubg = show(UBG, "Modules/UntitledBoxing.module.lua")

# Register embedded modules directly. Registration completes before Core.Modules.boot().
# Every module appears in the selector; on another game only a metadata stub is registered
# and the module source is never compiled or executed.
module_block = """-- EMBEDDED MODULE REGISTRATION (Hub V2 native build)
local modulesReady = false
local function registerEmbeddedModules()
    local env = (getgenv and getgenv()) or _G
    local Core = env.BrawlEmpire
    assert(type(Core) == "table" and type(Core.API) == "number" and type(Core.Modules) == "table", "Core API unavailable")
    assert(Core.API >= 1, "Core API 1 required")
    local registered, skipped, failed = 0, 0, 0
    local function register(id, name, version, tier, gameId, placeId, source)
        local matches = game.GameId == gameId or game.PlaceId == placeId
        local ok, reason = pcall(function()
            if not matches then
                local done, why = Core.Modules.register({
                    Id = id, Name = name, Version = version, Api = 1, Tier = tier,
                    GameIds = { gameId }, PlaceIds = { placeId }, Icon = "activity", Defaults = {},
                    Tabs = { { Name = name, Icon = "activity", Build = function() end } },
                })
                assert(done, why)
                return
            end
            local chunk, compileError = loadstring(source)
            assert(type(chunk) == "function", compileError or (name .. " compilation failed"))
            local loaded, why = chunk()
            assert(loaded ~= false, why or (name .. " returned false"))
            assert(type(Core.Modules.registry) == "table" and Core.Modules.registry[id], name .. " did not register its module Id")
        end)
        if not ok then failed += 1 warn("[Brawl Empire] " .. name .. " registration failed: " .. tostring(reason))
        elseif matches then registered += 1
        else skipped += 1 end
    end
    register("rebirth-champions-ultimate", "Rebirth Champions: Ultimate", "__RCU_VERSION__", "__RCU_TIER__", 7178032757, 74260430392611, __RCU_SOURCE__)
    register("untitled-boxing-game", "Untitled Boxing Game", "__UBG_VERSION__", "__UBG_TIER__", 4730278139, 13621938427, __UBG_SOURCE__)
    return { registered = registered, skipped = skipped, failed = failed }
end
local function bootModulesWhenReady()
    while not modulesReady and not Core.closed do task.wait() end
    if not Core.closed then Core.Modules.boot() end
end
task.spawn(function()
    local ok, summary = pcall(registerEmbeddedModules)
    if not ok then
        warn("[Brawl Empire] Embedded module registration failed: " .. tostring(summary))
        notify("Modules", "Some game modules could not be loaded. Check connection.", "Warning", 8)
    elseif summary.failed > 0 then
        notify("Modules", "Some game modules could not be registered. Check the console.", "Warning", 8)
    end
    modulesReady = true
end)
"""
for prefix, source in (("RCU", rcu), ("UBG", ubg)):
    version, tier = meta(source, "Version", "?"), meta(source, "Tier", "free")
    print(f"{prefix} catalog: version {version}, tier {tier}")
    module_block = module_block.replace(f"__{prefix}_VERSION__", version).replace(f"__{prefix}_TIER__", tier)
module_block = module_block.replace("__RCU_SOURCE__", lua_long(rcu)).replace("__UBG_SOURCE__", lua_long(ubg))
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
        local url = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/test/rcu-module-sync/HubV2.native.lua"
        local chunk, problem = loadstring(game:HttpGet(url))
        assert(chunk, problem)
        chunk()
    end)
end
end
""")
artifact = "".join(out) + hub
for forbidden in ("testhub.lua", "Universal.loader.lua", "RCU.loader.lua", "UntitledBoxing.loader.lua"):
    assert forbidden not in artifact, "legacy runtime reference remains: " + forbidden
assert artifact.count("local modulesReady = false") == 1
assert artifact.count("Core.Modules.boot()") == 1
open("HubV2.native.lua", "w", newline="\n").write(artifact)
print(f"Generated HubV2.native.lua ({len(artifact)} chars); {len(hub_edits)} Hub edits; {len(rcu_edits)} RCU edits.")
