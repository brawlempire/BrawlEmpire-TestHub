# Genera HubV2.native.lua desde fuentes fijadas. Se ejecuta al construir, nunca en Roblox.
import subprocess, lupa.lua54 as L

def show(ref, path):
    return subprocess.check_output(["git", "show", f"{ref}:{path}"]).decode().replace("\r\n", "\n")

HUB, UI = "c100df51d74668db9c612c4b731b62eb90e887e3", "74aee9c2a4ee939bd2f34aea7d6955562758f4e7"
loader = show("a27566029ac0e4462dfb959126370409a25f5191", "HubV2.lua")
block = loader[loader.index("local EDITS = {"):loader.index("local function reload")]

apply_edits = L.LuaRuntime().eval('''function(block, p)
    local E = load(block .. " return EDITS")()
    for i, e in ipairs(E) do
        local a, b = string.find(p, e[1], 1, true)
        assert(a and not string.find(p, e[1], b + 1, true), "anchor " .. i)
        local c = a - 1 + #e[3]
        p = p:sub(1, c) .. e[2] .. p:sub(c + 1)
    end
    return p
end''')
hub = apply_edits(block, show(HUB, "testhub.lua"))

bridge = "local install, reload = ...\n"
assert hub.count(bridge) == 1
hub = hub.replace(bridge, "local install, reload = HubUI.install, HubUI.reload\n")

# Los modulos van antes del hub para que no capturen ningun local suyo.
out = ["-- BRAWL EMPIRE | Hub V2 nativo (generado por tools/build_hubv2.py)\nlocal HubUI = {}\ndo\n"]
for name in ("Shell", "Polish", "Panels"):
    out.append(f"local {name.lower()} = (function()\n{show(UI, f'Modules/UI/{name}.lua')}\nend)()\n")
out.append('''function HubUI.install(api)
    shell(api)
    polish(api) -- antes de panels: filtra los temas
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
''')
open("HubV2.native.lua", "w", newline="\n").write("".join(out) + hub)
