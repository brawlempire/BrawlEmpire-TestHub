# Reproducible Hub V2 native builder. Run from the repository root with lupa==2.4 installed.
import re
import subprocess
import lupa.lua54 as L

HUB = "c100df51d74668db9c612c4b731b62eb90e887e3"
HUB_V2 = "a27566029ac0e4462dfb959126370409a25f5191"
UI = "334b5b9a50d6b7731fdfb6542ab4ba535e8db7dc"
RCU_BASE = "cc6f27b82f7b88d17f5df6df777ff9ac6ee3726b"
RCU_OVERLAY = "b95d9af1490ffe5acf23bc21374b277c11288ced"
UBG = "de8500f6f80d3ad43a63a0ddbcc181ac89785ebf"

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

# Apply the exact 19 Hub V2 edits defined by the pinned HubV2.lua.
hub_loader = show(HUB_V2, "HubV2.lua")
hub_block = hub_loader[hub_loader.index("local EDITS = {"):hub_loader.index("\n\nlocal function reload")]
hub_edits = extract_table(hub_block, "EDITS")
assert len(hub_edits) == 19, "expected all 19 Hub V2 edits"
hub = apply_hub(hub_edits, show(HUB, "testhub.lua"))
hub = hub.replace("local install, reload = ...", "local install, reload = HubUI.install, HubUI.reload")
assert hub.count("local install, reload = HubUI.install, HubUI.reload") == 1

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
