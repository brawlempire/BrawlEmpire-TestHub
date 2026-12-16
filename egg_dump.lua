-- TEMPORARY, read-only: copies EggController code. Calls no game functions, fires no events.
local player = game:GetService("Players").LocalPlayer
local module = player.PlayerScripts.Client.Controllers.EggController
local out = { "BE | EggController dump", "PlaceId " .. game.PlaceId }
local function add(text) out[#out + 1] = tostring(text) end

local okSource, source = pcall(function() return decompile(module) end)
add("=== decompile(EggController) ok=" .. tostring(okSource))
add(source)

local E = require(module)
local seen = {}
local function dump(label, fn, depth)
    if type(fn) ~= "function" or seen[fn] or depth > 3 then return end
    seen[fn] = true
    add("=== " .. label)
    local ok, constants = pcall(debug.getconstants, fn)
    if ok then
        local list = {}
        for i, value in pairs(constants) do list[#list + 1] = i .. "=" .. tostring(value) end
        add("constants: " .. table.concat(list, " | "))
    end
    local okUp, ups = pcall(debug.getupvalues, fn)
    if okUp then
        for i, value in pairs(ups) do
            add("upvalue " .. tostring(i) .. ": " .. typeof(value) .. " " .. tostring(value))
            if type(value) == "function" then
                dump(label .. " > upvalue " .. tostring(i), value, depth + 1)
            elseif type(value) == "table" then
                for key, item in pairs(value) do
                    if tostring(key):lower():find("autohatch", 1, true) then
                        add("  field " .. tostring(key) .. ": " .. typeof(item))
                        dump(label .. " > " .. tostring(key), item, depth + 1)
                    end
                end
            end
        end
    end
    local okProto, protos = pcall(debug.getprotos, fn)
    if okProto then
        for i, proto in ipairs(protos) do dump(label .. " > proto " .. i, proto, depth + 1) end
    end
end

for _, name in ipairs({ "autoHatch", "inputs", "KnitStart", "isAutoHatching" }) do
    dump(name, E[name], 0)
end

local text = table.concat(out, "\n")
if writefile then pcall(writefile, "egg_dump.txt", text) end
local copied = pcall(setclipboard, text)
game:GetService("StarterGui"):SetCore("SendNotification", {
    Title = "Egg dump",
    Text = copied and ("Copied: " .. #text .. " characters") or "Saved to egg_dump.txt",
})
