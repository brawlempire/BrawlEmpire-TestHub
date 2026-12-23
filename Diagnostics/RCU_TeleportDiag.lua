-- BRAWL EMPIRE | RCU teleport diagnostic v2 (READ ONLY)
-- Does not call game functions, fire remotes, press buttons or move the player.
-- (It only require()s TeleportFrame and the egg list.)
-- Open the native Teleport menu once before running it.

local EGG_NAME = nil -- optional: exact internal egg id, e.g. "Basic"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local out = {}
local function add(s) out[#out + 1] = s end

local function cut(s, n)
    s = tostring(s):gsub("%s+", " ")
    if #s > n then return s:sub(1, n) .. "~" end
    return s
end

local function desc(v)
    local t = typeof(v)
    if t == "Instance" then return v.ClassName .. ":" .. v.Name end
    if t == "string" then return '"' .. cut(v, 40) .. '"' end
    if t == "number" or t == "boolean" or t == "nil" then return tostring(v) end
    if t == "CFrame" or t == "Vector3" then return t .. "(present)" end
    if t == "table" then
        local keys, n = {}, 0
        for k in pairs(v) do
            n = n + 1
            if #keys < 8 then keys[#keys + 1] = tostring(k) end
        end
        table.sort(keys)
        local name = rawget(v, "name")
        return "table[" .. n .. "]" .. (type(name) == "string" and (" name=" .. cut(name, 30)) or "")
            .. "{" .. cut(table.concat(keys, ","), 100) .. "}"
    end
    return t
end

-- Keeps the index of every entry, including gaps.
local function indexed(tbl)
    local ids = {}
    for k in pairs(tbl) do if type(k) == "number" then ids[#ids + 1] = k end end
    table.sort(ids)
    local parts = {}
    for _, k in ipairs(ids) do parts[#parts + 1] = k .. "=" .. desc(tbl[k]) end
    return table.concat(parts, "; ")
end

local dbg = debug or {}
local getups = dbg.getupvalues or getupvalues
local getconsts = dbg.getconstants or getconstants
local getproto = dbg.getproto or getproto
local getprotos = dbg.getprotos or getprotos

local function argc(fn)
    local ok, n, va = pcall(dbg.info, fn, "a")
    if ok then return tostring(n) .. (va and "+vararg" or "") end
    return "?"
end

local function dumpFn(label, fn)
    add("## " .. label .. " args=" .. argc(fn))
    for _, pair in ipairs({ { "K", getconsts }, { "U", getups } }) do
        if pair[2] then
            local ok, res = pcall(pair[2], fn)
            add(pair[1] .. ": " .. (ok and indexed(res) or ("ERR " .. cut(res, 80))))
        else
            add(pair[1] .. ": unsupported")
        end
    end
    if type(decompile) == "function" then
        local ok, src = pcall(decompile, fn)
        add("SRC: " .. (ok and cut(src, 900) or ("ERR " .. cut(src, 80))))
    end
end

-- Walk nested prototypes. getproto(f, i, true) returns the LIVE closures (with upvalues).
local function walk(label, fn, depth)
    if depth > 3 or not getprotos then return end
    local ok, protos = pcall(getprotos, fn)
    if not ok then add(label .. " getprotos ERR " .. cut(protos, 80)) return end
    for i, proto in ipairs(protos) do
        local name = label .. "." .. i
        local live
        if getproto then
            local okLive, res = pcall(getproto, fn, i, true)
            if okLive and type(res) == "table" then live = res end
        end
        local count = live and #live or 0
        dumpFn(name .. " (live=" .. count .. ")", count > 0 and live[1] or proto)
        -- A few more instances show which captured value changes per map row.
        for j = 2, math.min(count, 3) do
            local okUp, ups = pcall(getups, live[j])
            if okUp then add("  live#" .. j .. " U: " .. indexed(ups)) end
        end
        walk(name, count > 0 and live[1] or proto, depth + 1)
    end
end

add("# CAPS")
for _, c in ipairs({
    { "getconstants", getconsts }, { "getupvalues", getups }, { "getproto", getproto },
    { "getprotos", getprotos }, { "getgc", getgc }, { "decompile", decompile },
    { "getscriptbytecode", getscriptbytecode }, { "writefile", writefile },
    { "getconnections", getconnections },
}) do
    add(c[1] .. "=" .. tostring(type(c[2]) == "function"))
end

local function find(root, path)
    local node = root
    for part in path:gmatch("[^%.]+") do
        node = node and node:FindFirstChild(part)
    end
    return node
end

local frameModule = find(player, "PlayerScripts.Client.Components.UI.Frames.TeleportFrame")
local catalogue
if not frameModule then
    add("TeleportFrame module NOT FOUND")
else
    local ok, frame = pcall(require, frameModule)
    if not ok or type(frame) ~= "table" then
        add("require ERR " .. cut(frame, 120))
    else
        for _, name in ipairs({ "opened", "setupFrames", "teleportToPosition" }) do
            local fn = frame[name]
            if type(fn) == "function" then
                dumpFn(name, fn)
                walk(name, fn, 1)
                if name == "setupFrames" and getups then
                    local okUp, ups = pcall(getups, fn)
                    if okUp then catalogue = ups[2] end
                end
            else
                add(name .. " missing")
            end
        end
    end
end

add("# EGG -> MAP")
local eggModule = find(ReplicatedStorage, "Shared.List.Pets.Eggs")
local okEggs, eggs = pcall(require, eggModule)
if okEggs and type(eggs) == "table" then
    local function show(id)
        local def = eggs[id]
        if type(def) ~= "table" then add(tostring(id) .. ": not found") return end
        local mapId = def.requiredMap
        local entry = type(catalogue) == "table" and mapId ~= nil and catalogue[tonumber(mapId) or mapId]
        add(tostring(id) .. " requiredMap=" .. desc(mapId) .. " fields=" .. desc(def))
        if entry then
            add("  -> " .. desc(entry) .. " cframe=" .. typeof(entry.cframe) .. " world=" .. desc(entry.world))
        end
    end
    if EGG_NAME then show(EGG_NAME) end
    local ordinary = false
    for id, def in pairs(eggs) do
        local low = tostring(id):lower()
        if low:find("christmas") and low:find("2026") then
            show(id)
        elseif not ordinary and type(def) == "table" and def.requiredMap ~= nil then
            ordinary = true
            show(id)
        end
    end
else
    add("Eggs require ERR " .. cut(eggs, 120))
end

-- Raw bytecode lets the call site (exact arguments) be disassembled offline.
local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function b64(data)
    local parts = {}
    for i = 1, #data, 3 do
        local a, b, c = data:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        for k = 1, 4 do
            local idx = math.floor(n / 64 ^ (4 - k)) % 64
            local pad = (k == 3 and not b) or (k == 4 and not c)
            parts[#parts + 1] = pad and "=" or ALPHA:sub(idx + 1, idx + 1)
        end
    end
    return table.concat(parts)
end

add("# BYTECODE")
if frameModule and type(getscriptbytecode) == "function" and type(writefile) == "function" then
    local ok, code = pcall(getscriptbytecode, frameModule)
    if ok and type(code) == "string" and #code > 0 then
        local okWrite, err = pcall(writefile, "RCU_TeleportFrame_b64.txt", b64(code))
        add(okWrite and ("saved RCU_TeleportFrame_b64.txt bytes=" .. #code) or ("write ERR " .. cut(err, 80)))
    else
        add("getscriptbytecode failed: " .. cut(code, 80))
    end
else
    add("bytecode export unavailable")
end

local report = table.concat(out, "\n")
if type(writefile) == "function" then pcall(writefile, "RCU_TeleportDiag.txt", report) end
local copy = setclipboard or toclipboard
local copied = type(copy) == "function" and pcall(copy, report)
print(report)
print("[BrawlEmpire] report chars=" .. #report .. " copied=" .. tostring(copied))
