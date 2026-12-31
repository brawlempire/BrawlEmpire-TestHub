-- BRAWL EMPIRE | Rebirth Champions: Ultimate module
-- API 1 | PlaceId restricted | English-first | safe, explicit actions only
-- Load after the Brawl Empire hub has exposed getgenv().BrawlEmpire.

local env = (getgenv and getgenv()) or _G
local Core = env.BrawlEmpire
if type(Core) ~= "table" or Core.API ~= 1 or type(Core.Modules) ~= "table" then
    warn("[BrawlEmpire RCU] Load Brawl Empire first (Core API 1 required).")
    return false
end

local PLACE_ID = 74260430392611
if game.PlaceId ~= PLACE_ID then
    warn("[BrawlEmpire RCU] This module only supports Rebirth Champions: Ultimate.")
    return false
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local player = Players.LocalPlayer

local function controller(name)
    local ok, result = pcall(function()
        return require(player.PlayerScripts.Client.Controllers[name])
    end)
    if ok then return result end
    return nil, tostring(result)
end

local function shared(path)
    local node = ReplicatedStorage:FindFirstChild("Shared")
    if not node then return nil, "Shared folder unavailable" end
    for part in string.gmatch(path, "[^%.]+") do
        node = node and node:FindFirstChild(part)
        if not node then return nil, "Missing Shared." .. path end
    end
    local ok, result = pcall(require, node)
    if ok then return result end
    return nil, tostring(result)
end

local function service(name)
    local ok, Knit = pcall(function() return require(ReplicatedStorage.Packages.Knit) end)
    if not ok then return nil, "Knit unavailable: " .. tostring(Knit) end
    local ok2, result = pcall(function() return Knit.GetService(name) end)
    if ok2 then return result end
    return nil, tostring(result)
end

local function readData()
    local c, why = controller("DataController")
    if not c then return nil, why end
    local ok, data = pcall(function() return c:getData() end)
    if ok and type(data) == "table" then return data end
    return nil, tostring(data)
end

local function eggList()
    local list, why = shared("List.Pets.Eggs")
    if type(list) == "table" then return list end
    return nil, why or "Egg definitions unavailable"
end

local function sortedKeys(tbl)
    local out = {}
    if type(tbl) ~= "table" then return out end
    for k in pairs(tbl) do out[#out + 1] = tostring(k) end
    table.sort(out)
    return out
end

local function short(v)
    local s = tostring(v)
    if #s > 100 then return s:sub(1, 97) .. "..." end
    return s
end

local function formatEggCost(value)
    local n = tonumber(value)
    if not n then return tostring(value or "Unknown") end
    if n < 1000 then return tostring(math.floor(n)) end
    local suffixes = {
        "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "N",
        "Dc", "Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd", "Ocd", "Nod",
        "Vg", "Uvg", "Dvg", "Tvg", "Qavg", "Qivg"
    }
    local tier = math.floor(math.log10(n) / 3)
    local suffix = suffixes[tier]
    if not suffix then return string.format("%.3e", n) end
    local scaled = n / (1000 ^ tier)
    local rounded = math.floor(scaled * 100 + 0.5) / 100
    local shown = string.format("%.2f", rounded):gsub("0+$", ""):gsub("%.$", "")
    return shown .. suffix
end

local function eggOptionsWithCosts(definitions)
    local entries = {}
    if type(definitions) ~= "table" then return {}, {} end
    for name, definition in pairs(definitions) do
        local cost = type(definition) == "table" and tonumber(definition.cost) or nil
        entries[#entries + 1] = { name = tostring(name), cost = cost }
    end
    table.sort(entries, function(a, b)
        local aHoliday = a.name:lower():find("christmas", 1, true) and a.name:find("2026", 1, true)
        local bHoliday = b.name:lower():find("christmas", 1, true) and b.name:find("2026", 1, true)
        -- Keep the active Christmas 2026 event egg as the only final entry.
        if aHoliday ~= bHoliday then return not aHoliday end
        if a.cost and b.cost and a.cost ~= b.cost then return a.cost < b.cost end
        if a.cost ~= b.cost then return a.cost ~= nil end
        return a.name < b.name
    end)
    local labels, lookup = {}, {}
    for _, entry in ipairs(entries) do
        local costText = entry.cost and formatEggCost(entry.cost) or "Unknown cost"
        local label = entry.name .. "  —  " .. costText
        labels[#labels + 1] = label
        lookup[label] = entry.name
    end
    return labels, lookup
end

local function valueSummary(value)
    local kind = typeof(value)
    if type(value) == "table" then
        local count = 0
        for _ in pairs(value) do count += 1 end
        return "table (" .. tostring(count) .. " entries)"
    end
    if type(value) == "number" or type(value) == "boolean" then
        return tostring(value)
    end
    if type(value) == "string" then
        return "string (" .. tostring(#value) .. " chars)"
    end
    return kind
end

local function methodNames(object)
    local found = {}
    if type(object) ~= "table" then return found end
    for key, value in pairs(object) do
        if type(value) == "function" then found[#found + 1] = tostring(key) end
    end
    table.sort(found)
    return found
end

local function clipboardFunction()
    local roots = { _G }
    if type(shared) == "table" then roots[#roots + 1] = shared end
    if type(getgenv) == "function" then
        local ok, value = pcall(getgenv)
        if ok and type(value) == "table" then roots[#roots + 1] = value end
    end
    for _, root in ipairs(roots) do
        for _, key in ipairs({ "setclipboard", "toclipboard", "writeclipboard", "set_clipboard" }) do
            if type(root[key]) == "function" then return root[key] end
        end
        local synApi = root.syn
        if type(synApi) == "table" and type(synApi.write_clipboard) == "function" then
            return synApi.write_clipboard
        end
        local clipboardApi = root.Clipboard
        if type(clipboardApi) == "table" and type(clipboardApi.set) == "function" then
            return function(value) return clipboardApi.set(value) end
        end
    end
    return nil
end

local function makeTab(ctx, page, name, iconName)
    local ui = ctx.ui
    local left = ui.section(page.left, name, iconName)
    local right = ui.section(page.right, "Status", "activity")
    return left, right
endlocal function addStatus(ui, parent, title, value, iconName)
    ui.info(parent, title, value or "Unavailable", iconName)
end

local function copyDiagnosticsNow(ctx, parent, tabName)
    local lines = {
        "BRAWL EMPIRE | RCU diagnostics",
        "Module: Rebirth Champions: Ultimate",
        "Version: " .. tostring(ctx.version or "unknown"),
        "PlaceId: " .. tostring(game.PlaceId),
        "UniverseId: " .. tostring(game.GameId),
        "Timestamp UTC: " .. os.date("!%Y-%m-%dT%H:%M:%SZ"),
        "Tab: " .. tostring(tabName),
        "--- Diagnostic values ---",
    }
    for _, object in ipairs(parent:GetDescendants()) do
        if object:IsA("TextLabel") and object.Text ~= "" and object.Text ~= "Copy" then
            local safeText = object.Text:gsub("%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x", "[ID hidden]")
            lines[#lines + 1] = safeText
        end
    end
    local clipboard = clipboardFunction()
    if not clipboard then
        ctx.notify("Diagnostics", "Clipboard unsupported. Use the tab's Copy diagnostics button.", "Warning")
        return false
    end
    local ok, result = pcall(clipboard, table.concat(lines, "\n"))
    if ok and result ~= false then
        ctx.notify("Diagnostics", tabName .. " report copied to clipboard. Paste it here.", "Success")
        return true
    end
    ctx.notify("Diagnostics", "Clipboard copy failed: " .. (ok and "executor returned false" or short(result)), "Error")
    return false
end


local function keyPreview(value, limit)
    if type(value) ~= "table" then return valueSummary(value) end
    local entries = {}
    for key, entry in pairs(value) do
        entries[#entries + 1] = { key = tostring(key), value = entry }
    end
    table.sort(entries, function(a, b) return a.key < b.key end)
    local out = {}
    for i = 1, math.min(#entries, limit or 10) do
        local item = entries[i]
        if type(item.value) == "table" then
            local fields = sortedKeys(item.value)
            out[#out + 1] = item.key .. "={" .. table.concat(fields, ",", 1, math.min(#fields, 8)) .. "}"
        else
            out[#out + 1] = item.key .. "=" .. valueSummary(item.value)
        end
    end
    return #entries .. " entries; " .. (#out > 0 and table.concat(out, " | ") or "empty")
end

local function methodReport(object, limit)
    local found = {}
    if type(object) ~= "table" then return "Unavailable" end
    for _, name in ipairs(methodNames(object)) do
        local fn = object[name]
        local detail = name
        if debug and type(debug.info) == "function" then
            local ok, count, variadic = pcall(debug.info, fn, "a")
            if ok and type(count) == "number" then
                detail = detail .. "(args=" .. tostring(count) .. (variadic and ",vararg" or "") .. ")"
            end
        end
        found[#found + 1] = detail
    end
    table.sort(found)
    local shown = {}
    for i = 1, math.min(#found, limit or 18) do shown[#shown + 1] = found[i] end
    return #found .. " methods: " .. (#shown > 0 and table.concat(shown, ", ") or "none")
end

local function scanControllerMethods(patterns)
    local folder
    local ok = pcall(function()
        folder = player.PlayerScripts.Client.Controllers
    end)
    if not ok or not folder then return "Controller folder unavailable" end
    local out = {}
    for _, child in ipairs(folder:GetChildren()) do
        local name = child.Name
        local low = name:lower()
        local matched = false
        for _, pattern in ipairs(patterns) do
            if low:find(pattern, 1, true) then matched = true break end
        end
        if matched then
            local object, why = controller(name)
            out[#out + 1] = name .. ": " .. (object and methodReport(object, 14) or short(why))
        end
    end
    table.sort(out)
    return #out > 0 and table.concat(out, " || ") or "No matching controllers found"
end

local function scanProgressionMethodsAcrossControllers()
    local folder
    local ok = pcall(function()
        folder = player.PlayerScripts.Client.Controllers
    end)
    if not ok or not folder then return "Controller folder unavailable" end
    local childrenOk, children = pcall(function() return folder:GetChildren() end)
    if not childrenOk or type(children) ~= "table" then return "Controller list unavailable" end
    local patterns = { "rebirth", "prestige", "quest", "upgrade", "world", "progress", "level", "rank" }
    local out, skipped = {}, 0
    for _, child in ipairs(children) do
        local nameOk, childName = pcall(function() return child.Name end)
        if nameOk and type(childName) == "string" then
            local objectOk, object = pcall(function() return controller(childName) end)
            if objectOk and type(object) == "table" then
                local methodsOk, methods = pcall(function() return methodNames(object) end)
                if methodsOk and type(methods) == "table" then
                    local matched = {}
                    for _, methodName in ipairs(methods) do
                        if type(methodName) == "string" then
                            local low = methodName:lower()
                            for _, pattern in ipairs(patterns) do
                                if low:find(pattern, 1, true) then
                                    local fnOk, fn = pcall(function() return object[methodName] end)
                                    local detail = methodName
                                    if fnOk and type(fn) == "function" and debug and type(debug.info) == "function" then
                                        local good, count, variadic = pcall(debug.info, fn, "a")
                                        if good and type(count) == "number" then
                                            detail = detail .. "(args=" .. tostring(count) .. (variadic and ",vararg" or "") .. ")"
                                        end
                                    end
                                    matched[#matched + 1] = detail
                                    break
                                end
                            end
                        end
                    end
                    if #matched > 0 then
                        table.sort(matched)
                        out[#out + 1] = childName .. ": " .. table.concat(matched, ", ")
                    end
                else
                    skipped += 1
                end
            elseif not objectOk then
                skipped += 1
            end
        end
    end
    table.sort(out)
    local shown = {}
    for i = 1, math.min(#out, 24) do shown[#shown + 1] = out[i] end
    local result = #shown > 0 and table.concat(shown, " || ") or "No matching methods found across controller modules"
    return result .. " | scanned=" .. tostring(#children) .. " | skipped=" .. tostring(skipped)
end

local function safeGetterSummary(object, name)
    if type(object) ~= "table" or type(object[name]) ~= "function" then
        return name .. ": unavailable"
    end
    local ok, value = pcall(function() return object[name](object) end)
    if not ok then return name .. ": call failed (" .. short(value) .. ")" end
    return name .. ": " .. keyPreview(value, 8)
end

local function readFunctionUpvalue(fn, index)
    local ok, first, second = pcall(debug.getupvalue, fn, index)
    if not ok or (first == nil and second == nil) then return nil, nil end
    -- Executors differ: standard Lua returns (name, value), while some
    -- Luau executors expose (value, name) or only the value.
    if type(first) == "string" then
        return first, second
    elseif type(second) == "string" then
        return second, first
    end
    return "upvalue#" .. tostring(index), first
end

local function functionUpvalueTableDetails(object, name, limit)
    local fn = type(object) == "table" and object[name]
    if type(fn) ~= "function" or not debug or type(debug.getupvalue) ~= "function" then
        return name .. " upvalue table details: unavailable"
    end
    local out = {}
    for i = 1, 20 do
        local upName, value = readFunctionUpvalue(fn, i)
        if upName == nil then break end
        if type(value) == "table" then
            local entries = {}
            for key, item in pairs(value) do
                local keyText = tostring(key):gsub("[\\r\\n\\t]", " ")
                local itemText = valueSummary(item):gsub("[\\r\\n\\t]", " ")
                if type(item) == "table" then
                    local nested = {}
                    for nestedKey, nestedValue in pairs(item) do
                        nested[#nested+1] = tostring(nestedKey) .. "=" .. valueSummary(nestedValue)
                    end
                    table.sort(nested)
                    if #nested > 0 then itemText = itemText .. "[" .. table.concat(nested, ",") .. "]" end
                elseif type(item) == "function" and debug and type(debug.getconstants) == "function" then
                    local constOk, constants = pcall(debug.getconstants, item)
                    if constOk and type(constants) == "table" then
                        local names = {}
                        for _, constant in ipairs(constants) do
                            if type(constant) == "string" and #constant < 90 then names[#names+1] = constant end
                            if #names >= 16 then break end
                        end
                        if #names > 0 then itemText = itemText .. "[constants:" .. table.concat(names, ",") .. "]" end
                    end
                end
                if #keyText > 70 then keyText = keyText:sub(1,67) .. "..." end
                if #itemText > 260 then itemText = itemText:sub(1,257) .. "..." end
                entries[#entries+1] = keyText .. "=" .. itemText
            end
            table.sort(entries)
            local maxItems = limit or 12
            local shown = {}
            for j = 1, math.min(#entries, maxItems) do shown[#shown+1] = entries[j] end
            out[#out+1] = tostring(upName) .. " entries(" .. tostring(#entries) .. "): "
                .. (#shown > 0 and table.concat(shown, " || ") or "empty")
        end
    end
    return name .. " upvalue tables: " .. (#out > 0 and table.concat(out, " | ") or "none")
end

local function teleportFunctionDeepSummary(object, name)
    local fn = type(object) == "table" and object[name]
    if type(fn) ~= "function" then return name .. " deep summary: unavailable" end
    local out, protoDetails = {}, {}
    if debug and type(debug.getupvalue) == "function" then
        for i = 1, 16 do
            local upName, value = readFunctionUpvalue(fn, i)
            if upName == nil then break end
            local detail = tostring(upName) .. "=" .. typeof(value)
            if typeof(value) == "Instance" then
                detail = detail .. "(" .. value.ClassName .. ":" .. value.Name .. ")"
            elseif type(value) == "table" then
                local keys = {}
                for k, v in pairs(value) do keys[#keys+1] = tostring(k) .. ":" .. typeof(v) end
                table.sort(keys)
                local shown = {}
                for j = 1, math.min(#keys, 32) do shown[#shown+1] = keys[j] end
                detail = detail .. "{" .. table.concat(shown, ",") .. "}"
            elseif type(value) == "function" and debug.getconstants then
                local ok, constants = pcall(debug.getconstants, value)
                if ok and type(constants) == "table" then
                    local names = {}
                    for _, c in ipairs(constants) do
                        if type(c) == "string" and #c <= 80 then names[#names+1] = c end
                        if #names >= 20 then break end
                    end
                    if #names > 0 then detail = detail .. "[const:" .. table.concat(names, ",") .. "]" end
                end
            elseif type(value) == "string" or type(value) == "number" or type(value) == "boolean" then
                detail = detail .. "(" .. tostring(value) .. ")"
            end
            out[#out+1] = detail
        end
    end
    if debug and type(debug.getprotos) == "function" and type(debug.getconstants) == "function" then
        local ok, protos = pcall(debug.getprotos, fn)
        if ok and type(protos) == "table" then
            for i, proto in ipairs(protos) do
                local cOk, constants = pcall(debug.getconstants, proto)
                local values = {}
                if cOk and type(constants) == "table" then
                    for _, c in ipairs(constants) do
                        if type(c) == "string" or type(c) == "number" or type(c) == "boolean" then values[#values+1] = tostring(c) end
                    end
                end
                local argInfo = "args=?"
                if debug and type(debug.info) == "function" then
                    local aOk, count, variadic = pcall(debug.info, proto, "a")
                    if aOk then argInfo = "args=" .. tostring(count) .. (variadic and ",vararg" or "") end
                end
                local protoUps = {}
                if debug and type(debug.getupvalue) == "function" then
                    for u = 1, 12 do
                        local upName, upValue = readFunctionUpvalue(proto, u)
                        if upName == nil then break end
                        local upText = tostring(upName) .. "=" .. valueSummary(upValue)
                        if type(upValue) == "function" and debug.getconstants then
                            local uOk, uConstants = pcall(debug.getconstants, upValue)
                            if uOk and type(uConstants) == "table" then
                                local uNames = {}
                                for _, uc in ipairs(uConstants) do
                                    if type(uc) == "string" or type(uc) == "number" then uNames[#uNames+1] = tostring(uc) end
                                    if #uNames >= 12 then break end
                                end
                                if #uNames > 0 then upText = upText .. "[const:" .. table.concat(uNames, ",") .. "]" end
                            end
                        end
                        protoUps[#protoUps+1] = upText
                    end
                end
                local protoSource = ""
                if type(decompile) == "function" then
                    local dOk, source = pcall(decompile, proto)
                    if dOk and type(source) == "string" and source ~= "" then
                        source = source:gsub("%s+", " ")
                        if #source > 700 then source = source:sub(1,697) .. "..." end
                        protoSource = " source=" .. source
                    end
                end
                -- Some executors expose getprotos as constant-only prototypes. Try
                -- getproto as a separate, read-only route to the actual nested closure.
                local closureDetail = ""
                if debug and type(debug.getproto) == "function" then
                    local gOk, closure = pcall(debug.getproto, fn, i)
                    if gOk and type(closure) == "function" then
                        local cArgs = "args=?"
                        if type(debug.info) == "function" then
                            local aOk, count, variadic = pcall(debug.info, closure, "a")
                            if aOk then cArgs = "args=" .. tostring(count) .. (variadic and ",vararg" or "") end
                        end
                        local cConstants = ""
                        if type(debug.getconstants) == "function" then
                            local cOk, list = pcall(debug.getconstants, closure)
                            if cOk and type(list) == "table" then
                                local readable = {}
                                for _, item in ipairs(list) do
                                    if type(item) == "string" or type(item) == "number" or type(item) == "boolean" then
                                        readable[#readable+1] = tostring(item)
                                    end
                                    if #readable >= 48 then break end
                                end
                                cConstants = " constants={" .. table.concat(readable, "|") .. "}"
                            end
                        end
                        local cUps = {}
                        if type(debug.getupvalue) == "function" then
                            for u = 1, 12 do
                                local upName, upValue = readFunctionUpvalue(closure, u)
                                if upName == nil then break end
                                cUps[#cUps+1] = tostring(upName) .. "=" .. valueSummary(upValue)
                            end
                        end
                        local cSource = ""
                        if type(decompile) == "function" then
                            local dOk, source = pcall(decompile, closure)
                            if dOk and type(source) == "string" and source ~= "" then
                                source = source:gsub("%s+", " ")
                                if #source > 1000 then source = source:sub(1,997) .. "..." end
                                cSource = " source=" .. source
                            end
                        end
                        closureDetail = " getproto={" .. cArgs .. cConstants
                            .. (#cUps > 0 and " upvalues={" .. table.concat(cUps, ";") .. "}" or "")
                            .. cSource .. "}"
                    elseif not gOk then
                        closureDetail = " getproto-error=" .. short(closure)
                    else
                        closureDetail = " getproto-type=" .. typeof(closure)
                    end
                else
                    closureDetail = " getproto=unsupported"
                end
                protoDetails[#protoDetails+1] = "#" .. tostring(i) .. "[" .. argInfo .. "]{" .. table.concat(values, ",") .. "}"
                    .. ( #protoUps > 0 and " upvalues=" .. table.concat(protoUps, ";") or "")
                    .. protoSource .. closureDetail
                if #protoDetails >= 12 then break end
            end
        end
    end
    return name .. " deep upvalues: " .. (#out > 0 and table.concat(out, " || ") or "unavailable")
        .. " || nested proto constants: " .. (#protoDetails > 0 and table.concat(protoDetails, " || ") or "unavailable")
end

local function functionUpvalueSummary(object, name)
    local fn = type(object) == "table" and object[name]
    if type(fn) ~= "function" then return name .. ": unavailable" end
    if not debug or type(debug.getupvalue) ~= "function" then
        return name .. " upvalues: inspection unsupported"
    end
    local out = {}
    for i = 1, 20 do
        local upName, value = readFunctionUpvalue(fn, i)
        if upName == nil then break end
        out[#out + 1] = tostring(i) .. ":" .. tostring(upName) .. "=" .. valueSummary(value)
    end
    return name .. " upvalues (" .. tostring(#out) .. "): " .. (#out > 0 and table.concat(out, " | ") or "none")
end

local function functionSourceSummary(object, name)
    local fn = type(object) == "table" and object[name]
    if type(fn) ~= "function" then return name .. ": unavailable" end
    if type(decompile) ~= "function" then return name .. " source: decompile unsupported" end
    local ok, source = pcall(decompile, fn)
    if not ok or type(source) ~= "string" or source == "" then
        return name .. " source: unavailable"
    end
    source = source:gsub("%s+", " ")
    if #source > 420 then source = source:sub(1, 417) .. "..." end
    return name .. " source: " .. source
end

local function functionConstantSummary(object, name)
    local fn = type(object) == "table" and object[name]
    if type(fn) ~= "function" then return name .. ": unavailable" end
    if not debug or type(debug.getconstants) ~= "function" then
        return name .. ": constants inspection unsupported"
    end
    local ok, constants = pcall(debug.getconstants, fn)
    if not ok or type(constants) ~= "table" then
        return name .. ": constants unavailable"
    end
    local out = {}
    for _, value in ipairs(constants) do
        if type(value) == "string" and #value > 0 then
            out[#out + 1] = value:sub(1, 48)
        elseif type(value) == "number" or type(value) == "boolean" then
            out[#out + 1] = tostring(value)
        end
        if #out >= 72 then break end
    end
    return name .. " constants (" .. tostring(#constants) .. " total): " .. (#out > 0 and table.concat(out, " | ") or "no readable constants")
end


local function expandedFunctionInternals(object, name)
    local fn = type(object) == "table" and object[name]
    if type(fn) ~= "function" then return name .. ": unavailable" end
    local out = {}
    if debug and type(debug.getconstants) == "function" then
        local ok, constants = pcall(debug.getconstants, fn)
        if ok and type(constants) == "table" then
            for i, value in ipairs(constants) do
                local kind = typeof(value)
                local shown = tostring(value):gsub("[\r\n\t]", " ")
                if #shown > 180 then shown = shown:sub(1,177) .. "..." end
                out[#out+1] = tostring(i) .. ":" .. kind .. "=" .. shown
            end
        else
            out[#out+1] = "constants unavailable"
        end
    else
        out[#out+1] = "getconstants unsupported"
    end
    local protoText = "protos unavailable"
    if debug and type(debug.getprotos) == "function" then
        local ok, protos = pcall(debug.getprotos, fn)
        if ok and type(protos) == "table" then
            protoText = "nested protos=" .. tostring(#protos)
                .. " (count only; not invoked)"
        end
    end
    return name .. " expanded constants [" .. tostring(#out) .. "]: "
        .. (#out > 0 and table.concat(out, " | ") or "none") .. " || " .. protoText
end

local function eggDefinitionSample(definitions)
    if type(definitions) ~= "table" then return "Egg definitions unavailable" end
    local names = sortedKeys(definitions)
    local out = {}
    for i = 1, math.min(3, #names) do
        local name, def = names[i], definitions[names[i]]
        local fields = {}
        if type(def) == "table" then
            for key, value in pairs(def) do
                local kind, shown = typeof(value), ""
                if type(value) == "string" or type(value) == "number" or type(value) == "boolean" then
                    shown = tostring(value)
                elseif type(value) == "table" then
                    local count = 0
                    for _ in pairs(value) do count += 1 end
                    shown = "table(" .. tostring(count) .. ")"
                    if key == "pets" then
                        local petNames = {}
                        for petKey, petValue in pairs(value) do
                            petNames[#petNames+1] = tostring(type(petKey) == "string" and petKey or petValue)
                        end
                        table.sort(petNames)
                        local preview = {}
                        for j = 1, math.min(5, #petNames) do preview[#preview+1] = petNames[j] end
                        shown = shown .. "{" .. table.concat(preview, ",") .. "}"
                    end
                else
                    shown = kind
                end
                fields[#fields+1] = tostring(key) .. "=" .. shown
            end
            table.sort(fields)
        else
            fields[1] = "definition=" .. typeof(def)
        end
        out[#out+1] = name .. "{" .. table.concat(fields, "; ") .. "}"
    end
    return "3 egg definitions sample: " .. (#out > 0 and table.concat(out, " || ") or "empty")
end

local function eggButtonConnectionSummary()
    local names = {"Auto", "Open1", "Open3"}
    local out = {}
    local ok, root = pcall(function()
        return player.PlayerGui.MainUI.Menus.EggDisplayFrame.Main.Buttons
    end)
    if not ok or not root then return "Egg Buttons unavailable" end
    for _, name in ipairs(names) do
        local frame = root:FindFirstChild(name)
        local button = frame and frame:FindFirstChild("Click")
        local row = name .. ": "
        if not button or not button:IsA("GuiButton") then
            row = row .. "Click GuiButton unavailable"
        elseif type(getconnections) ~= "function" then
            row = row .. "getconnections unsupported"
        else
            local details = {}
            for _, signalName in ipairs({"Activated", "MouseButton1Click"}) do
                local signalOk, signal = pcall(function() return button[signalName] end)
                if signalOk and signal then
                    local listOk, connections = pcall(getconnections, signal)
                    if listOk and type(connections) == "table" then
                        local enabled = 0
                        for _, connection in ipairs(connections) do
                            if connection and connection.Enabled ~= false then enabled += 1 end
                        end
                        details[#details+1] = signalName .. "=" .. tostring(#connections)
                            .. " (enabled=" .. tostring(enabled) .. ")"
                    else
                        details[#details+1] = signalName .. "=unavailable"
                    end
                end
            end
            row = row .. (#details > 0 and table.concat(details, ", ") or "no exposed connections")
        end
        out[#out+1] = row
    end
    return table.concat(out, " || ")
end

local function mapCatalogueSummary(mapController, data, definitions)
    if type(mapController) ~= "table" or type(mapController.getCurrentMap) ~= "function"
        or not debug or type(debug.getupvalue) ~= "function" then
        return "Map catalogue unavailable"
    end
    local catalogue
    for index = 1, 12 do
        local upName, value = readFunctionUpvalue(mapController.getCurrentMap, index)
        if upName == nil then break end
        if type(value) == "table" and next(value) ~= nil then
            local first
            for _, candidate in pairs(value) do
                if type(candidate) == "table" and type(candidate.name) == "string" then
                    first = candidate
                    break
                end
            end
            if first then catalogue = value break end
        end
    end
    if not catalogue then return "Map catalogue table not identified" end
    local ids = {}
    for id, entry in pairs(catalogue) do
        if type(entry) == "table" and type(entry.name) == "string" then
            ids[#ids + 1] = { id = tonumber(id) or tostring(id), entry = entry }
        end
    end
    table.sort(ids, function(a, b)
        if type(a.id) == "number" and type(b.id) == "number" then return a.id < b.id end
        return tostring(a.id) < tostring(b.id)
    end)
    local unlocked = type(data) == "table" and type(data.maps) == "table" and data.maps or {}
    local lines = {}
    for _, item in ipairs(ids) do
        local e = item.entry
        local world = e.world and tostring(e.world) or "1"
        local flags = {}
        if e.alwaysUnlocked then flags[#flags + 1] = "always" end
        if e.unlocksAt then flags[#flags + 1] = "unlocksAt=" .. tostring(e.unlocksAt) end
        flags[#flags + 1] = unlocked[tonumber(item.id) or item.id] ~= nil and "owned" or "not-in-player-map-list"
        lines[#lines + 1] = tostring(item.id) .. ":" .. e.name .. " [world=" .. world .. "," .. table.concat(flags, ",") .. "]"
    end
    local eggMaps = {}
    if type(definitions) == "table" then
        for eggName, def in pairs(definitions) do
            local mapId = type(def) == "table" and tonumber(def.requiredMap) or nil
            if mapId then eggMaps[mapId] = (eggMaps[mapId] or 0) + 1 end
        end
    end
    local mapCounts = {}
    for mapId, count in pairs(eggMaps) do mapCounts[#mapCounts + 1] = tostring(mapId) .. "=" .. tostring(count) .. " eggs" end
    table.sort(mapCounts, function(a,b) return tonumber(a:match("^(%d+)")) < tonumber(b:match("^(%d+)")) end)
    return "Map catalogue (" .. tostring(#ids) .. "): " .. table.concat(lines, " | ")
        .. " || Egg requiredMap counts: " .. table.concat(mapCounts, ", ")
end

local function travelApiDiscoverySummary()
    local rows, seen = {}, {}
    local function inspectModule(moduleScript, category)
        if not moduleScript:IsA("ModuleScript") then return end
        local ok, object = pcall(require, moduleScript)
        if not ok or type(object) ~= "table" then return end
        local methods = {}
        for key, value in pairs(object) do
            if type(key) == "string" and type(value) == "function" then
                local low = key:lower()
                if low:find("teleport", 1, true) or low:find("travel", 1, true)
                    or low:find("world", 1, true) or low:find("map", 1, true)
                    or low:find("zone", 1, true) then
                    local signature = "args=unknown"
                    if debug and type(debug.info) == "function" then
                        local sigOk, count, variadic = pcall(debug.info, value, "a")
                        if sigOk then signature = "args=" .. tostring(count) .. (variadic and ", vararg" or "") end
                    end
                    methods[#methods+1] = key .. " [" .. signature .. "]"
                end
            end
        end
        if #methods > 0 then
            table.sort(methods)
            local line = category .. "/" .. moduleScript.Name .. ": " .. table.concat(methods, ", ")
            if not seen[line] then seen[line] = true; rows[#rows+1] = line end
        end
        if moduleScript.Name == "MapController" then
            for _, methodName in ipairs({"setCurrentMap", "getCurrentMap", "hasVisitedMap", "setCustomZone", "getCurrentCustomZone"}) do
                if type(object[methodName]) == "function" then
                    rows[#rows+1] = "MapController " .. functionConstantSummary(object, methodName)
                    rows[#rows+1] = "MapController " .. functionUpvalueSummary(object, methodName)
                    rows[#rows+1] = "MapController " .. functionSourceSummary(object, methodName)
                    if methodName == "setCurrentMap" or methodName == "getCurrentMap" or methodName == "hasVisitedMap" then
                        rows[#rows+1] = "MapController " .. functionUpvalueTableDetails(object, methodName, 16)
                    end
                end
            end
        if moduleScript.Name == "MapController" and type(object.getCurrentMap) == "function" then
            local mapData = readData()
            local definitions = eggList()
            rows[#rows+1] = mapCatalogueSummary(object, mapData, definitions)
        end
        if moduleScript.Name == "MapController" and type(object.setCurrentMap) == "function" then
            rows[#rows+1] = "MapController setCurrentMap dependency details: " .. functionUpvalueTableDetails(object, "setCurrentMap", 8)
        end
        elseif moduleScript.Name == "EggController" and type(object.teleportToEgg) == "function" then
            rows[#rows+1] = "EggController " .. functionConstantSummary(object, "teleportToEgg")
            rows[#rows+1] = "EggController " .. functionUpvalueSummary(object, "teleportToEgg")
            rows[#rows+1] = "EggController " .. functionSourceSummary(object, "teleportToEgg")
        end
    end
    local controllers = player:FindFirstChild("PlayerScripts")
    controllers = controllers and controllers:FindFirstChild("Client")
    controllers = controllers and controllers:FindFirstChild("Controllers")
    if controllers then
        for _, child in ipairs(controllers:GetChildren()) do
            pcall(inspectModule, child, "Controller")
        end
    else
        rows[#rows+1] = "Client.Controllers folder unavailable"
    end
    -- Read-only prioritized scan: identify real call-sites, not every controller
    -- that merely receives MapController during KnitInit.
    local strongHits, initHits, scannedMethods = {}, {}, 0
    local clientRoot = player:FindFirstChild("PlayerScripts")
    clientRoot = clientRoot and clientRoot:FindFirstChild("Client")
    local function inspectCallSite(moduleScript, moduleObject)
        for methodName, methodValue in pairs(moduleObject) do
            if type(methodName) == "string" and type(methodValue) == "function" then
                scannedMethods += 1
                local constOk, constants = pcall(debug.getconstants, methodValue)
                if constOk and type(constants) == "table" then
                    local flags, readable = {}, {}
                    for _, constant in ipairs(constants) do
                        if type(constant) == "string" then
                            if constant == "setCurrentMap" or constant == "TeleportFrame"
                                or constant == "Teleport" or constant == "MapController"
                                or constant == "currentMap" or constant == "mapId" then
                                flags[constant] = true
                            end
                            if constant:lower():find("teleport", 1, true)
                                or constant:lower():find("map", 1, true)
                                or constant == "setCurrentMap" then
                                if #readable < 18 then readable[#readable+1] = constant:sub(1, 64) end
                            end
                        end
                    end
                    local exactSetter = flags.setCurrentMap == true
                    local uiFrame = flags.TeleportFrame == true
                    local teleportMapPair = flags.Teleport == true and flags.MapController == true
                    local mapInit = methodName == "KnitInit" and flags.MapController == true
                    if exactSetter or uiFrame or teleportMapPair then
                        local argText = "args=?"
                        if debug and type(debug.info) == "function" then
                            local sigOk, count, variadic = pcall(debug.info, methodValue, "a")
                            if sigOk then argText = "args=" .. tostring(count) .. (variadic and ",vararg" or "") end
                        end
                        local rank = exactSetter and "SETTER-REFERENCE"
                            or uiFrame and "TELEPORT-UI"
                            or "TELEPORT+MAP"
                        local detail = rank .. " " .. moduleScript.Name .. "." .. methodName
                            .. " [" .. argText .. "] constants={" .. table.concat(readable, " | ") .. "}"
                        if exactSetter or uiFrame then
                            detail = detail .. " || " .. functionUpvalueSummary(moduleObject, methodName)
                            detail = detail .. " || " .. functionSourceSummary(moduleObject, methodName)
                        end
                        strongHits[#strongHits+1] = detail
                    elseif mapInit then
                        initHits[#initHits+1] = moduleScript.Name .. ".KnitInit"
                    end
                end
            end
        end
    end
    if clientRoot and debug and type(debug.getconstants) == "function" then
        local seenModules = {}
        for _, moduleScript in ipairs(clientRoot:GetDescendants()) do
            if moduleScript:IsA("ModuleScript") then
                local pathOk, fullName = pcall(function() return moduleScript:GetFullName() end)
                fullName = pathOk and fullName or moduleScript.Name
                -- Only inspect controller modules already used by the previous diagnostic.
                if fullName:find(".Controllers.", 1, true) then
                    local moduleOk, moduleObject = pcall(require, moduleScript)
                    if moduleOk and type(moduleObject) == "table" and not seenModules[fullName] then
                        seenModules[fullName] = true
                        inspectCallSite(moduleScript, moduleObject)
                    end
                end
            end
        end
    end
    table.sort(strongHits)
    table.sort(initHits)
    local strongPreview = {}
    for i = 1, math.min(#strongHits, 32) do strongPreview[#strongPreview+1] = strongHits[i] end
    local initPreview = {}
    for i = 1, math.min(#initHits, 18) do initPreview[#initPreview+1] = initHits[i] end
    rows[#rows+1] = "Prioritized teleport call-sites: " .. tostring(#strongHits)
        .. " matches across " .. tostring(scannedMethods) .. " methods: "
        .. (#strongPreview > 0 and table.concat(strongPreview, " || ") or "No exact setter/UI call-sites found")
    rows[#rows+1] = "MapController KnitInit-only references (not call-sites): "
        .. tostring(#initHits) .. ": " .. (#initPreview > 0 and table.concat(initPreview, ", ") or "none")
    local moduleCandidates = {}
    if clientRoot then
        for _, item in ipairs(clientRoot:GetDescendants()) do
            if item:IsA("ModuleScript") then
                local low = item.Name:lower()
                if low:find("teleport",1,true) or low:find("map",1,true)
                    or low:find("menu",1,true) or low:find("interface",1,true) then
                    local ok, fullName = pcall(function() return item:GetFullName() end)
                    moduleCandidates[#moduleCandidates+1] = ok and fullName or item.Name
                end
            end
        end
    end
    table.sort(moduleCandidates)
    local modulePreview = {}
    for i = 1, math.min(#moduleCandidates, 24) do modulePreview[#modulePreview+1] = moduleCandidates[i] end
    rows[#rows+1] = "Unrequired UI/map module candidates (names only): "
        .. tostring(#moduleCandidates) .. ": "
        .. (#modulePreview > 0 and table.concat(modulePreview, " | ") or "none")

    -- Inspect only the two concrete native teleport components discovered above.
    -- Requiring these components is diagnostic only; no methods are invoked.
    local targetPaths = {
        "Components.UI.Frames.TeleportFrame",
        "Components.World.TeleportToDestination",
    }
    local function findClientModule(relativePath)
        local node = clientRoot
        for part in string.gmatch(relativePath, "[^%.]+") do
            node = node and node:FindFirstChild(part)
        end
        return node
    end
    for _, relativePath in ipairs(targetPaths) do
        local moduleScript = findClientModule(relativePath)
        if not moduleScript or not moduleScript:IsA("ModuleScript") then
            rows[#rows+1] = "Target module " .. relativePath .. ": not found"
        else
            local moduleOk, object = pcall(require, moduleScript)
            if not moduleOk then
                rows[#rows+1] = "Target module " .. relativePath .. ": require failed (" .. short(object) .. ")"
            elseif type(object) ~= "table" then
                rows[#rows+1] = "Target module " .. relativePath .. ": returned " .. type(object)
            else
                local methods = {}
                for key, fn in pairs(object) do
                    if type(key) == "string" and type(fn) == "function" then
                        local argText = "args=?"
                        if debug and type(debug.info) == "function" then
                            local sigOk, count, variadic = pcall(debug.info, fn, "a")
                            if sigOk then argText = "args=" .. tostring(count) .. (variadic and ",vararg" or "") end
                        end
                        local constants = {}
                        if debug and type(debug.getconstants) == "function" then
                            local constOk, values = pcall(debug.getconstants, fn)
                            if constOk and type(values) == "table" then
                                for _, value in ipairs(values) do
                                    if type(value) == "string" and (
                                        value:lower():find("teleport",1,true)
                                        or value:lower():find("map",1,true)
                                        or value:lower():find("world",1,true)
                                        or value:lower():find("unlock",1,true)
                                        or value:lower():find("purchase",1,true)
                                        or value == "Fire"
                                    ) then
                                        constants[#constants+1] = value:sub(1,64)
                                    end
                                end
                            end
                        end
                        methods[#methods+1] = {
                            name = key,
                            detail = key .. "[" .. argText .. "]"
                                .. (#constants > 0 and " constants={" .. table.concat(constants, ",") .. "}" or ""),
                            relevant = #constants > 0 or key:lower():find("teleport",1,true)
                                or key:lower():find("map",1,true) or key:lower():find("click",1,true)
                                or key:lower():find("select",1,true) or key:lower():find("open",1,true)
                        }
                    end
                end
                table.sort(methods, function(a,b) return a.name < b.name end)
                local shown = {}
                for _, method in ipairs(methods) do
                    if method.relevant and #shown < 24 then
                        shown[#shown+1] = method.detail
                        rows[#rows+1] = "Target " .. moduleScript.Name .. "." .. method.name
                            .. " || " .. functionConstantSummary(object, method.name)
                            .. " || " .. functionUpvalueSummary(object, method.name)
                            .. " || " .. functionUpvalueTableDetails(object, method.name, 24)
                            .. " || " .. teleportFunctionDeepSummary(object, method.name)
                            .. " || " .. functionSourceSummary(object, method.name)
                    end
                end
                rows[#rows+1] = "Target module " .. relativePath .. " methods: "
                    .. tostring(#methods) .. " total; " .. (#shown > 0 and table.concat(shown, " | ") or "no relevant exported methods")
            end
        end
    end

    local data, dataWhy = readData()
    if type(data) == "table" then
        local keys = {}
        for key, value in pairs(data) do
            local low = tostring(key):lower()
            if low:find("world", 1, true) or low:find("map", 1, true)
                or low:find("zone", 1, true) then
                keys[#keys+1] = tostring(key) .. "=" .. valueSummary(value)
            end
        end
        table.sort(keys)
        rows[#rows+1] = "Player data map/world fields: " .. (#keys > 0 and table.concat(keys, " || ") or "none at root")
        local maps = data.maps
        if type(maps) == "table" then
            local samples = {}
            for key, value in pairs(maps) do
                local entryKeys = {}
                if type(value) == "table" then
                    for entryKey in pairs(value) do entryKeys[#entryKeys+1] = tostring(entryKey) end
                    table.sort(entryKeys)
                end
                samples[#samples+1] = tostring(key) .. "=" .. valueSummary(value) .. "{" .. table.concat(entryKeys, ",") .. "}"
                if #samples >= 8 then break end
            end
            rows[#rows+1] = "maps schema sample (max 8): " .. table.concat(samples, " || ")
        end
        if type(data.currentMap) == "table" then
            local current = {}
            for key, value in pairs(data.currentMap) do current[#current+1] = tostring(key) .. "=" .. valueSummary(value) end
            table.sort(current)
            rows[#rows+1] = "currentMap fields: " .. table.concat(current, " || ")
        end
    else
        rows[#rows+1] = "Player data unavailable: " .. tostring(dataWhy)
    end
    table.sort(rows)
    return #rows > 0 and table.concat(rows, " || ") or "No travel/map controller methods exposed"
end

local function eggOpenRemoteSummary()
    local matches, seen = {}, {}
    local roots = {ReplicatedStorage}
    local packages = ReplicatedStorage:FindFirstChild("Packages")
    if packages then
        local knit = packages:FindFirstChild("Knit")
        if knit then roots[#roots+1] = knit end
    end
    for _, root in ipairs(roots) do
        local ok, descendants = pcall(function() return root:GetDescendants() end)
        if ok then
            for _, object in ipairs(descendants) do
                if object:IsA("RemoteEvent") or object:IsA("RemoteFunction") or object:IsA("UnreliableRemoteEvent") then
                    local name = tostring(object.Name)
                    local low = name:lower()
                    if low:find("openegg",1,true) or low:find("egg",1,true) or low:find("hatch",1,true) then
                        local path = object.ClassName .. " " .. object:GetFullName()
                        if not seen[path] then seen[path]=true; matches[#matches+1]=path end
                    end
                end
            end
        end
    end
    table.sort(matches)
    local shown = {}
    for i=1,math.min(30,#matches) do shown[#shown+1]=matches[i] end
    return "matching network object names/classes only (not invoked): "
        .. (#shown>0 and table.concat(shown," || ") or "none found")
        .. (#matches>30 and (" || +" .. tostring(#matches-30) .. " more") or "")
end

local function indexEggMappingSummary(data, definitions)
    if type(data) ~= "table" or type(definitions) ~= "table" then
        return "Index or egg definitions unavailable"
    end
    local index = data.index
    if type(index) ~= "table" then return "Player Index table unavailable" end
    local eggNames = sortedKeys(definitions)
    local chosen = eggNames[1]
    for _, name in ipairs(eggNames) do
        if name:lower():find("christmas", 1, true) and name:find("2026", 1, true) then
            chosen = name
            break
        end
    end
    local definition = definitions[chosen]
    local pets = type(definition) == "table" and definition.pets
    if type(pets) ~= "table" then return "Selected egg pet list unavailable: " .. tostring(chosen) end
    local petNames, matched, sample = {}, 0, {}
    for key, value in pairs(pets) do
        local petName = type(key) == "string" and key or (type(value) == "string" and value or nil)
        if petName then
            petNames[#petNames + 1] = petName
            local prefix = petName:lower() .. ":"
            local found = false
            for indexKey, owned in pairs(index) do
                if type(indexKey) == "string" and indexKey:lower():sub(1, #prefix) == prefix and owned then
                    found = true
                    break
                end
            end
            if found then matched += 1 end
            if #sample < 10 then sample[#sample + 1] = petName .. "=" .. (found and "owned" or "missing") end
        end
    end
    table.sort(sample)
    return "Egg " .. tostring(chosen) .. ": pet entries=" .. tostring(#petNames)
        .. "; prefix matches=" .. tostring(matched)
        .. "; sample=" .. (#sample > 0 and table.concat(sample, " | ") or "no string pet names")
end


local function nativeAutoButtonSummary()
    local ok, playerGui = pcall(function() return player:FindFirstChildOfClass("PlayerGui") end)
    if not ok or not playerGui then return "PlayerGui unavailable" end
    local found = {}
    for _, object in ipairs(playerGui:GetDescendants()) do
        if object:IsA("GuiButton") or object:IsA("TextLabel") or object:IsA("ImageLabel") then
            local name = tostring(object.Name or "")
            local text = ""
            if object:IsA("TextButton") or object:IsA("TextLabel") then
                pcall(function() text = tostring(object.Text or "") end)
            end
            local searchable = (name .. " " .. text):lower()
            local relevant = searchable:find("auto", 1, true)
                or searchable:find("hatch", 1, true)
                or searchable:find("open1", 1, true)
                or searchable:find("open13", 1, true)
                or searchable:find("stopautohatch", 1, true)
                or searchable:find("autom", 1, true)
                or searchable:find("abrir 1", 1, true)
            if relevant then
                local path, className, visible, active, position = "?", "?", false, false, "?"
                pcall(function()
                    path, className = object:GetFullName(), object.ClassName
                    visible = object.Visible
                    active = object:IsA("GuiButton") and object.Active or false
                    local p, z = object.AbsolutePosition, object.AbsoluteSize
                    position = string.format("%.0f,%.0f %.0fx%.0f", p.X, p.Y, z.X, z.Y)
                end)
                found[#found + 1] = {
                    visible = visible,
                    line = (visible and "VISIBLE " or "hidden ") .. (active and "ACTIVE " or "")
                        .. className .. " " .. path .. " text=" .. string.format("%q", text:sub(1, 32))
                        .. " [" .. position .. "]"
                }
            end
        end
    end
    table.sort(found, function(a, b)
        if a.visible ~= b.visible then return a.visible end
        return a.line < b.line
    end)
    local shown = {}
    for i = 1, math.min(#found, 24) do shown[#shown + 1] = found[i].line end
    return tostring(#found) .. " focused UI candidates (visible first): "
        .. (#shown > 0 and table.concat(shown, " || ") or "none")
end

local function nativeEggControlsSummary()
    local root
    local ok = pcall(function()
        root = player.PlayerGui.MainUI.Menus.EggDisplayFrame.Main
    end)
    if not ok or not root then return "EggDisplayFrame.Main unavailable" end
    local out = {}
    local function describe(object)
        local name, className, text, visible, active, size = "?", "?", "", "?", "?", "?"
        pcall(function()
            name, className = object.Name, object.ClassName
            if object:IsA("TextLabel") or object:IsA("TextButton") then text = tostring(object.Text or "") end
            if object:IsA("GuiObject") then
                visible = tostring(object.Visible)
                active = tostring(object.Active)
                size = string.format("%.0fx%.0f", object.AbsoluteSize.X, object.AbsoluteSize.Y)
            end
        end)
        return className .. " " .. name .. ' text="' .. text:sub(1, 28) .. '" visible=' .. visible .. " active=" .. active .. " size=" .. size
    end
    for _, object in ipairs(root:GetDescendants()) do
        if #out >= 55 then break end
        out[#out + 1] = describe(object)
    end
    table.sort(out)
    return "Main descendants (" .. tostring(#out) .. " shown): " .. (#out > 0 and table.concat(out, " || ") or "none")
end

local function nativeEggButtonsSummary()
    local root
    local ok = pcall(function()
        root = player.PlayerGui.MainUI.Menus.EggDisplayFrame.Main.Buttons
    end)
    if not ok or not root then return "EggDisplayFrame.Main.Buttons unavailable" end
    local out = {}
    local function describe(object)
        local name, className, text, visible, active, size, image = "?", "?", "", "?", "?", "?", ""
        pcall(function()
            name, className = object.Name, object.ClassName
            if object:IsA("TextLabel") or object:IsA("TextButton") then text = tostring(object.Text or "") end
            if object:IsA("ImageLabel") or object:IsA("ImageButton") then image = tostring(object.Image or "") end
            if object:IsA("GuiObject") then
                visible = tostring(object.Visible)
                active = tostring(object.Active)
                size = string.format("%.0fx%.0f", object.AbsoluteSize.X, object.AbsoluteSize.Y)
            end
        end)
        return className .. " " .. name .. ' text="' .. text:sub(1, 24) .. '" visible=' .. visible
            .. " active=" .. active .. " size=" .. size .. (image ~= "" and (" image=" .. image:sub(1, 42)) or "")
    end
    for _, object in ipairs(root:GetChildren()) do
        out[#out + 1] = "CHILD " .. describe(object)
        for _, nested in ipairs(object:GetDescendants()) do
            if #out >= 64 then break end
            if nested:IsA("GuiButton") or nested:IsA("TextLabel") or nested:IsA("ImageLabel") then
                out[#out + 1] = "NESTED " .. describe(nested)
            end
        end
        if #out >= 64 then break end
    end
    return "Buttons tree (" .. tostring(#out) .. " entries): " .. (#out > 0 and table.concat(out, " || ") or "empty")
end

local function functionUpvalueShapeSummary(object, name)
    local fn = type(object) == "table" and object[name]
    if type(fn) ~= "function" then return name .. ": unavailable" end
    if not debug or type(debug.getupvalue) ~= "function" then return name .. ": upvalue shape inspection unsupported" end
    local out = {}
    for i = 1, 20 do
        local upName, value = readFunctionUpvalue(fn, i)
        if upName == nil then break end
        local detail = tostring(i) .. ":" .. tostring(upName) .. "=" .. typeof(value)
        if type(value) == "table" then
            local keys = {}
            for key, item in pairs(value) do
                keys[#keys + 1] = tostring(key) .. ":" .. typeof(item)
            end
            table.sort(keys)
            local preview = {}
            for j = 1, math.min(#keys, 16) do preview[#preview + 1] = keys[j] end
            detail = detail .. "{" .. table.concat(preview, ",") .. (#keys > 16 and ",..." or "") .. "}"
        elseif typeof(value) == "Instance" then
            pcall(function() detail = detail .. "[" .. value.ClassName .. ":" .. value:GetFullName() .. "]" end)
        end
        out[#out + 1] = detail
    end
    return name .. " upvalue shapes (" .. tostring(#out) .. "): "
        .. (#out > 0 and table.concat(out, " | ") or "none")
end
local function methodSignature(object, name)
    local fn = type(object) == "table" and object[name]
    if type(fn) ~= "function" then return name .. ": unavailable" end
    if not debug or type(debug.info) ~= "function" then return name .. ": signature inspection unsupported" end
    local ok, count, variadic = pcall(debug.info, fn, "a")
    if not ok then return name .. ": signature unavailable" end
    return name .. "(args=" .. tostring(count) .. (variadic and ", vararg" or "") .. ")"
end

local function nativeTeleportMenuSummary()
    local gui = player:FindFirstChildOfClass("PlayerGui")
    if not gui then return "PlayerGui unavailable" end
    local frame = gui:FindFirstChild("TeleportFrame", true)
    local rows = {}
    local function add(s)
        if #rows < 95 then rows[#rows + 1] = tostring(s) end
    end
    if not frame then return "TeleportFrame not found. Open the native Teletransportarse menu and inspect again." end
    add("MENU=" .. frame:GetFullName() .. " [" .. frame.ClassName .. "]")
    local holder = frame:FindFirstChild("Holder", true)
    if holder then
        add("HOLDER=" .. holder:GetFullName())
        for _, mapRow in ipairs(holder:GetChildren()) do
            local bits = {mapRow.Name .. ":" .. mapRow.ClassName}
            for _, child in ipairs(mapRow:GetDescendants()) do
                if child:IsA("GuiObject") then
                    local label = child.Name .. ":" .. child.ClassName
                    if child:IsA("TextLabel") or child:IsA("TextButton") then
                        label = label .. "=" .. short(child.Text)
                    end
                    bits[#bits + 1] = label
                end
            end
            add("MAPROW " .. table.concat(bits, " | "))
        end
    else
        add("Holder not found under TeleportFrame")
    end
    local function connectionInfo(object, signalName)
        if type(getconnections) ~= "function" then return signalName .. "=getconnections unavailable" end
        local ok, signal = pcall(function() return object[signalName] end)
        if not ok or not signal then return nil end
        local got, connections = pcall(getconnections, signal)
        if not got or type(connections) ~= "table" then return signalName .. "=unreadable" end
        local parts = {signalName .. "=" .. tostring(#connections)}
        for index, connection in ipairs(connections) do
            if index > 4 then break end
            local fn = connection.Function or connection.Callback
            if type(fn) == "function" and debug and type(debug.info) == "function" then
                local infoOk, source, name, line = pcall(debug.info, fn, "sln")
                if infoOk then
                    parts[#parts + 1] = "cb" .. index .. "[" .. short(source) .. ":" .. short(name) .. ":" .. tostring(line) .. "]"
                end
            end
        end
        return table.concat(parts, " ")
    end
    local inspectCount = 0
    for _, object in ipairs(frame:GetDescendants()) do
        if object:IsA("GuiObject") then
            local path = object:GetFullName()
            local signals = {}
            for _, signalName in ipairs({"InputBegan", "InputEnded", "Activated"}) do
                local info = connectionInfo(object, signalName)
                if info then signals[#signals + 1] = info end
            end
            if #signals > 0 then
                add("EVENT " .. path .. " [" .. table.concat(signals, " ") .. "]")
                inspectCount += 1
            end
        end
    end
    local modules = {}
    local folder
    pcall(function() folder = player.PlayerScripts.Client.Controllers end)
    if folder then
        for _, module in ipairs(folder:GetChildren()) do
            if module:IsA("ModuleScript") then modules[#modules + 1] = module.Name end
        end
    end
    table.sort(modules)
    add("GUIOBJECTS_WITH_EVENTS=" .. tostring(inspectCount))
    add("CONTROLLER_MODULES=" .. table.concat(modules, ","))
    return table.concat(rows, " || ")
end
-- Map navigation helper: reads map state and highlights the native menu row.
-- It never teleports or presses buttons; the player confirms in the native menu.
local MapNav = {}

function MapNav.info(mapController, mapId)
    local info = { id = mapId, name = "Map " .. tostring(mapId), current = false, available = nil }
    if type(mapController) ~= "table" then return info end
    for index = 1, 12 do
        local ok, upName, value = pcall(readFunctionUpvalue, mapController.getCurrentMap, index)
        if not ok or upName == nil then break end
        local entry = type(value) == "table" and (value[mapId] or value[tostring(mapId)])
        if type(entry) == "table" and type(entry.name) == "string" then
            info.name = entry.name
            if entry.alwaysUnlocked then info.available = true end
            break
        end
    end
    local ok, current = pcall(function() return mapController:getCurrentMap() end)
    if ok then
        if type(current) == "table" then current = current.id or current.mapId or current.name end
        info.current = current ~= nil and (tonumber(current) == mapId or current == info.name)
    end
    local data = readData()
    if data and type(data.maps) == "table" and (data.maps[mapId] or data.maps[tostring(mapId)]) then
        info.available = true
    end
    if not info.available then
        local okVisit, visited = pcall(function() return mapController:hasVisitedMap(mapId) end)
        if okVisit and type(visited) == "boolean" then info.available = visited end
    end
    return info
end

function MapNav.findMapId(mapController, mapName)
    if type(mapController) ~= "table" or type(mapController.getCurrentMap) ~= "function"
        or type(mapName) ~= "string" then
        return nil, "Map catalogue unavailable"
    end
    local wanted = mapName:lower():gsub("^%s+", ""):gsub("%s+$", "")
    local foundId = nil
    for index = 1, 12 do
        local upName, catalogue = readFunctionUpvalue(mapController.getCurrentMap, index)
        if upName == nil then break end
        if type(catalogue) == "table" then
            for id, entry in pairs(catalogue) do
                if type(entry) == "table" and type(entry.name) == "string" then
                    local candidate = entry.name:lower():gsub("^%s+", ""):gsub("%s+$", "")
                    if candidate == wanted then
                        local numericId = tonumber(id)
                        if not numericId then return nil, "Matching map has a non-numeric ID" end
                        if foundId and foundId ~= numericId then
                            return nil, "More than one map matches this egg name"
                        end
                        foundId = numericId
                    end
                end
            end
        end
    end
    return foundId, foundId and "Exact map-name match" or "No exact map-name match"
end

function MapNav.clear()
    if MapNav.stroke then MapNav.stroke:Destroy() MapNav.stroke = nil end
end

function MapNav.activate(info, mapController, mapId)
    -- Resolve the exact native row and prefer the same signals used by its GUI button.
    -- If Delta reports a successful signal fire but the map does not change, invoke
    -- the row's zero-argument native callback as a final fallback.
    local ok, holder = pcall(function()
        return player.PlayerGui.MainUI.Menus.TeleportFrame.Main.List.Holder
    end)
    if not ok or not holder then return false, "Native teleport list unavailable" end
    local wanted = tostring(info.name):lower()
    local matchedRow
    for _, row in ipairs(holder:GetChildren()) do
        if row:IsA("GuiObject") then
            local match = row.Name:lower() == wanted
            for _, child in ipairs(row:GetDescendants()) do
                if (child:IsA("TextLabel") or child:IsA("TextButton")) and child.Text:lower() == wanted then
                    match = true
                end
            end
            if match then matchedRow = row break end
        end
    end
    if not matchedRow then return false, "Native row not found: " .. tostring(info.name) end
    local click = matchedRow:FindFirstChild("Click", true)
    if not click or not click:IsA("GuiButton") then
        if matchedRow:IsA("GuiButton") then click = matchedRow end
    end
    if not click or not click:IsA("GuiButton") then
        return false, "Native row has no GuiButton named Click"
    end
    if not click.Visible or not click.Active then
        return false, "Native teleport button is hidden or inactive; open Teletransportarse"
    end
    local function confirmed()
        if not mapController or mapId == nil then return false end
        local state = MapNav.info(mapController, mapId)
        return state.current == true
    end
    local failures = {}
    local activated, activateError = pcall(function() click:Activate() end)
    if activated then
        task.wait(0.35)
        if confirmed() then return true, "Native button activated and map change confirmed" end
    else
        failures[#failures + 1] = "Activate: " .. short(activateError)
    end
    local signalAttempts = { "MouseButton1Click", "Activated", "MouseButton1Down", "MouseButton1Up" }
    local fireSignal = firesignal
    if type(fireSignal) == "function" then
        for _, signalName in ipairs(signalAttempts) do
            local signalOk, signal = pcall(function() return click[signalName] end)
            if signalOk and signal then
                local fired, fireError = pcall(fireSignal, signal)
                if fired then
                    task.wait(0.35)
                    if confirmed() then
                        return true, "Native " .. signalName .. " fired; map change confirmed"
                    end
                else
                    failures[#failures + 1] = signalName .. ": " .. short(fireError)
                end
            end
        end
    else
        failures[#failures + 1] = "firesignal unavailable"
    end
    if type(getconnections) == "function" then
        for _, signalName in ipairs({"MouseButton1Click", "Activated"}) do
            local signalOk, signal = pcall(function() return click[signalName] end)
            if signalOk and signal then
                local got, connections = pcall(getconnections, signal)
                if got and type(connections) == "table" then
                    for _, connection in ipairs(connections) do
                        local callback = connection.Function or connection.Callback
                        if type(callback) == "function" then
                            local argOk, argCount = pcall(debug.info, callback, "a")
                            if argOk and argCount == 0 then
                                local called, callError = pcall(callback)
                                if called then
                                    task.wait(0.35)
                                    if confirmed() then
                                        return true, "Native button callback invoked; map change confirmed"
                                    end
                                else
                                    failures[#failures + 1] = "callback: " .. short(callError)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return false, "Native button was found, but no activation changed the map. " .. table.concat(failures, " | ")
end

function MapNav.highlight(info)
    MapNav.clear()
    local ok, holder = pcall(function()
        return player.PlayerGui.MainUI.Menus.TeleportFrame.Main.List.Holder
    end)
    if not ok then return false end
    local wanted = info.name:lower()
    for _, row in ipairs(holder:GetChildren()) do
        if row:IsA("GuiObject") then
            local match = row.Name:lower() == wanted
            for _, child in ipairs(row:GetDescendants()) do
                if (child:IsA("TextLabel") or child:IsA("TextButton")) and child.Text:lower() == wanted then
                    match = true
                end
            end
            if match then
                local stroke = Instance.new("UIStroke")
                stroke.Name = "BEMapHighlight"
                stroke.Color = Color3.fromRGB(255, 200, 40)
                stroke.Thickness = 4
                stroke.Parent = row
                MapNav.stroke = stroke
                pcall(function()
                    local list = holder.Parent
                    if list:IsA("ScrollingFrame") then
                        local y = row.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y
                        list.CanvasPosition = Vector2.new(list.CanvasPosition.X, math.max(0, y))
                    end
                end)
                return true
            end
        end
    end
    return false
end


local function nativeTeleportCallbackSummary()
    local rows = {}
    local ok, holder = pcall(function()
        return player.PlayerGui.MainUI.Menus.TeleportFrame.Main.List.Holder
    end)
    if not ok or not holder then return "Holder unavailable" end
    local node = player:FindFirstChild("PlayerScripts")
    node = node and node:FindFirstChild("Client")
    for _, part in ipairs({"Components", "UI", "Frames", "TeleportFrame"}) do
        node = node and node:FindFirstChild(part)
    end
    if node and node:IsA("ModuleScript") then
        local required, object = pcall(require, node)
        if required and type(object) == "table" then
            for _, name in ipairs({"setupFrames", "teleportToPosition"}) do
                if type(object[name]) == "function" then
                    rows[#rows+1] = functionConstantSummary(object, name)
                    rows[#rows+1] = functionUpvalueSummary(object, name)
                    rows[#rows+1] = functionUpvalueTableDetails(object, name, 12)
                    rows[#rows+1] = functionSourceSummary(object, name)
                    rows[#rows+1] = teleportFunctionDeepSummary(object, name)
                end
            end
            -- Inspect (never invoke) the actual nested callback that builds each
            -- map row. Its constants previously identified teleportToPosition.
            local setup = object.setupFrames
            if type(setup) == "function" then
                local protoApi = debug and debug.getproto
                if type(protoApi) == "function" then
                    for protoIndex = 1, 3 do
                        local protoOk, callback = pcall(protoApi, setup, protoIndex)
                        local cloneOk, clonedCallback = pcall(protoApi, setup, protoIndex, true)
                        if type(clonedCallback) == "function" then
                            callback = clonedCallback
                            protoOk = cloneOk
                        end
                        if not protoOk then
                            rows[#rows+1] = "setupFrames proto #" .. protoIndex .. " getproto error: " .. short(callback)
                        elseif type(callback) == "function" then
                            local parts = {"setupFrames nested callback #" .. protoIndex}
                            if debug and type(debug.info) == "function" then
                                local infoOk, argc, variadic = pcall(debug.info, callback, "a")
                                if infoOk then parts[#parts+1] = "args=" .. tostring(argc) .. (variadic and "+vararg" or "") end
                            end
                            if debug and type(debug.getconstants) == "function" then
                                local constOk, constants = pcall(debug.getconstants, callback)
                                if constOk and type(constants) == "table" then
                                    local values = {}
                                    for _, value in ipairs(constants) do
                                        if type(value) == "string" or type(value) == "number" or type(value) == "boolean" then
                                            values[#values+1] = tostring(value)
                                        end
                                        if #values >= 64 then break end
                                    end
                                    parts[#parts+1] = "constants={" .. table.concat(values, "|") .. "}"
                                end
                            end
                            if debug and type(debug.getupvalue) == "function" then
                                local ups = {}
                                for upIndex = 1, 16 do
                                    local upName, value = readFunctionUpvalue(callback, upIndex)
                                    if upName == nil then break end
                                    ups[#ups+1] = tostring(upName) .. "=" .. valueSummary(value)
                                end
                                if #ups > 0 then parts[#parts+1] = "upvalues={" .. table.concat(ups, ";") .. "}" end
                            end
                            if type(decompile) == "function" then
                                local sourceOk, source = pcall(decompile, callback)
                                if sourceOk and type(source) == "string" and source ~= "" then
                                    source = source:gsub("%s+", " ")
                                    if #source > 2600 then source = source:sub(1, 2597) .. "..." end
                                    parts[#parts+1] = "source=" .. source
                                else
                                    parts[#parts+1] = "source unavailable: " .. short(source)
                                end
                            end
                            rows[#rows+1] = table.concat(parts, " || ")
                        elseif callback ~= nil then
                            rows[#rows+1] = "setupFrames proto #" .. protoIndex .. " type=" .. typeof(callback)
                        end
                    end
                else
                    rows[#rows+1] = "setupFrames nested callback inspection unsupported (debug.getproto unavailable)"
                end
            end
        else
            rows[#rows+1] = "TeleportFrame require failed: " .. short(object)
        end
    else
        rows[#rows+1] = "TeleportFrame module unavailable"
    end
    local count = 0
    for _, row in ipairs(holder:GetChildren()) do
        if row:IsA("GuiObject") then
            count += 1
            local details = {row.Name .. "<" .. row.ClassName .. ">"}
            for _, item in ipairs(row:GetDescendants()) do
                if #details >= 24 then break end
                local desc = item.Name .. "<" .. item.ClassName .. ">"
                if item:IsA("TextLabel") or item:IsA("TextButton") then
                    desc = desc .. "=" .. tostring(item.Text):sub(1, 48)
                end
                details[#details+1] = desc
                if item:IsA("GuiButton") and type(getconnections) == "function" then
                    for _, signalName in ipairs({"Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up"}) do
                        local signalOk, signal = pcall(function() return item[signalName] end)
                        if signalOk and signal then
                            local connOk, connections = pcall(getconnections, signal)
                            if connOk and type(connections) == "table" then
                                details[#details+1] = signalName .. " connections=" .. tostring(#connections)
                                for j = 1, math.min(#connections, 2) do
                                    local connection = connections[j]
                                    local callback = connection and (connection.Function or connection.Callback)
                                    if type(callback) == "function" then
                                        local args = "?"
                                        if debug and type(debug.info) == "function" then
                                            local sigOk, n, variadic = pcall(debug.info, callback, "a")
                                            if sigOk then args = tostring(n) .. (variadic and "+vararg" or "") end
                                        end
                                        details[#details+1] = "callback args=" .. args
                                        if debug and type(debug.getconstants) == "function" then
                                            local constOk, constants = pcall(debug.getconstants, callback)
                                            if constOk and type(constants) == "table" then
                                                local values = {}
                                                for _, value in ipairs(constants) do
                                                    if type(value) == "string" and #values < 10 then values[#values+1] = value:sub(1, 40) end
                                                end
                                                details[#details+1] = "callback constants={" .. table.concat(values, "|") .. "}"
                                            end
                                        end
                                        if debug and type(debug.getupvalue) == "function" then
                                            local ups = {}
                                            for n = 1, 6 do
                                                local upName, value = readFunctionUpvalue(callback, n)
                                                if upName == nil then break end
                                                ups[#ups+1] = tostring(upName) .. "=" .. valueSummary(value)
                                            end
                                            if #ups > 0 then details[#details+1] = "callback upvalues={" .. table.concat(ups, "|") .. "}" end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            rows[#rows+1] = "ROW " .. tostring(count) .. ": " .. table.concat(details, " ; ")
            if count >= 12 then break end
        end
    end
    rows[#rows+1] = "Rows inspected=" .. tostring(count) .. "; callbacks inspected only, never invoked"
    return table.concat(rows, "\n")
end

local scanEggNetworkObjects

local function buildEggs(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Egg Automation", "egg")
    local status = ui.info(left, "Current egg", "Checking...", "egg")
    local hatchState = ui.info(left, "Auto hatch", "Unknown", "activity")
    local nativeControl = ui.info(left, "Native Auto control", "Not inspected", "activity")
    local selectedName = ui.info(left, "Selected egg", "Choose an egg", "list")
    local selectedMap = ui.info(left, "Required map", "—", "map")
    local selectedPets = ui.info(left, "Pets in egg", "—", "paw-print")
    local listStatus = ui.info(right, "Egg definitions", "Checking...", "list")
    local currentController, controllerError = controller("EggController")
    local eggs, eggError = eggList()
    local selectedEgg = nil
    local eggOptions, eggOptionLookup = eggOptionsWithCosts(eggs)

    local function showSelected(name, definitions)
        local definition = definitions and definitions[name]
        selectedEgg = name
        selectedName.Text = name or "Choose an egg"
        if type(definition) ~= "table" then
            selectedMap.Text, selectedPets.Text = "—", "—"
            return
        end
        selectedMap.Text = tostring(definition.requiredMap or "Unknown")
        local petCount = 0
        if type(definition.pets) == "table" then
            for _ in pairs(definition.pets) do petCount += 1 end
        end
        selectedPets.Text = tostring(petCount) .. " listed"
    end

    local function renderEggs(E, definitions)
        if E then
            local ok, value = pcall(function() return E:getCurrentEgg() end)
            status.Text = ok and (value ~= "" and tostring(value) or "Not near an egg") or "Read failed"
            local ok2, active = pcall(function() return E:isAutoHatching() end)
            hatchState.Text = ok2 and (active and "Active" or "Inactive") or "Read failed"
            addStatus(ui, right, "isAutoHatching()", ok2 and tostring(active) or ("Read failed: " .. short(active)), "activity")
            addStatus(ui, right, "_isAutoHatching raw", valueSummary(E._isAutoHatching), "database")
            local ok3, canStart = pcall(function() return E:canStartHatching() end)
            addStatus(ui, right, "canStartHatching()", ok3 and tostring(canStart) or "Read failed", "shield")
            addStatus(ui, right, "getCurrentEgg() raw", ok and valueSummary(value) .. " / " .. tostring(value) or "Read failed", "egg")
            addStatus(ui, right, "getOpenParams()", safeGetterSummary(E, "getOpenParams"), "code")
            addStatus(ui, right, "getClosestEgg signature", (function()
                local fn = E.getClosestEgg
                if type(fn) ~= "function" or not debug or type(debug.info) ~= "function" then return "Unavailable" end
                local good, count, variadic = pcall(debug.info, fn, "a")
                return good and ("args=" .. tostring(count) .. (variadic and ", vararg" or "")) or "Unavailable"
            end)(), "code")
            addStatus(ui, right, "EggController state fields", (function()
                local keys = {}
                for key, field in pairs(E) do
                    if type(key) == "string" and type(field) ~= "function" then keys[#keys + 1] = key end
                end
                table.sort(keys)
                return #keys > 0 and table.concat(keys, ", ") or "No direct state fields"
            end)(), "database")
            addStatus(ui, right, "EggController API", methodReport(E, 24), "code")
        else
            status.Text = "Controller unavailable"
            hatchState.Text = short(controllerError)
        end

        if definitions then
            local keys = sortedKeys(definitions)
            listStatus.Text = tostring(#keys) .. " definitions found"
            local preview = {}
            for i = 1, math.min(#keys, 12) do preview[#preview + 1] = keys[i] end
            addStatus(ui, right, "Egg IDs (first 12)", table.concat(preview, ", "), "list")
            if not selectedEgg or not definitions[selectedEgg] then
                showSelected(keys[1], definitions)
            else
                showSelected(selectedEgg, definitions)
            end
        else
            listStatus.Text = short(eggError)
        end
    end

    renderEggs(currentController, eggs)
    local RunService = game:GetService("RunService")
    local lastRefresh = 0
    ctx.connect(RunService.Heartbeat, function()
        if os.clock() - lastRefresh < 0.5 then return end
        lastRefresh = os.clock()
        local E = currentController
        if not E then return end
        local ok, active = pcall(function() return E:isAutoHatching() end)
        hatchState.Text = ok and (active and "Active" or "Inactive") or "Read failed"
    end)
    -- Always render the selector row. If the game data is unavailable,
    -- expose the reason instead of silently hiding the control.
    local selectorOptions = #eggOptions > 0 and eggOptions or { "Egg data unavailable" }
    ui.dropdown(left, "Select egg (lowest → highest cost)", selectorOptions, function(choice)
        if choice == "Egg data unavailable" then
            ctx.notify("Egg Automation", short(eggError or "Egg definitions are empty"), "Warning")
            return
        end
        local eggName = eggOptionLookup[choice]
        if eggName then showSelected(eggName, eggs) end
    end)

    local teleportMenuStatus = ui.info(left, "Native teleport menu", "Open the game's Teletransportarse menu, then run the inspector.", "map")
    ui.action(left, "Inspect native teleport menu + travel APIs", "Inspect", function()
        teleportMenuStatus.Text = "Scanning teleport menu and MapController..."
        task.spawn(function()
            local menuOk, menuResult = pcall(nativeTeleportMenuSummary)
            local apiOk, apiResult = pcall(travelApiDiscoverySummary)
            local callbackOk, callbackResult = pcall(nativeTeleportCallbackSummary)
            local report = (menuOk and tostring(menuResult) or ("Menu inspection failed: " .. short(menuResult)))
                .. "\\n--- NATIVE ROW CALLBACKS + TELEPORTFRAME INTERNALS (READ ONLY) ---\\n"
                .. (callbackOk and tostring(callbackResult) or ("Callback inspection failed: " .. short(callbackResult)))
                .. "\\n--- WORLD / MAP TRAVEL APIs ---\\n"
                .. (apiOk and tostring(apiResult) or ("Travel API discovery failed: " .. short(apiResult)))
            teleportMenuStatus.Text = short(report, 1800)
            local clipboard = clipboardFunction()
            if not clipboard then
                ctx.notify("Native teleport", "Inspection finished, but clipboard is unsupported.", "Warning")
                return
            end
            local payload = table.concat({
                "BRAWL EMPIRE | Native teleport menu + travel API inspection",
                "Version: " .. tostring(ctx.version or "unknown"),
                "PlaceId: " .. tostring(game.PlaceId),
                "UniverseId: " .. tostring(game.GameId),
                "Timestamp UTC: " .. os.date("!%Y-%m-%dT%H:%M:%SZ"),
                "--- Read-only menu + controller inspection ---",
                report,
            }, "\\n")
            local copied, copyResult = pcall(clipboard, payload)
            if copied and copyResult ~= false then
                ctx.notify("Native teleport", "Menu and travel API inspection copied. Paste the report here.", "Success")
            else
                ctx.notify("Native teleport", "Inspection finished, but clipboard copy failed: " .. short(copyResult), "Error")
            end
        end)
    end, { icon = "scan", desc = "Read-only scan of the native teleport menu and MapController/world travel APIs. Does not press buttons or teleport.", width = 76 })

    local travelStatus = ui.info(left, "Egg travel", "Ready", "navigation")
    local travelRun = 0

    local function findSelectedEggModel(eggName)
        if type(eggName) ~= "string" or eggName == "" then
            return nil, "Select an egg first."
        end
        local CollectionService = game:GetService("CollectionService")
        local tagged = CollectionService:GetTagged("Egg")
        local exact, attributeMatch = nil, nil
        for _, candidate in ipairs(tagged) do
            if candidate and candidate:IsDescendantOf(workspace) then
                local ok, result = pcall(function()
                    if candidate.Name == eggName then return "exact" end
                    local attributes = {
                        "eggId", "eggName", "globalEggId", "luckyEggHuntId"
                    }
                    for _, attributeName in ipairs(attributes) do
                        local value = candidate:GetAttribute(attributeName)
                        if value ~= nil and tostring(value) == eggName then
                            return "attribute"
                        end
                    end
                    return nil
                end)
                if ok and result == "exact" then exact = candidate break end
                if ok and result == "attribute" then attributeMatch = attributeMatch or candidate end
            end
        end
        local model = exact or attributeMatch
        if not model then
            return nil, "No loaded world model matched '" .. eggName .. "'. It may belong to another map or be an event egg."
        end
        return model
    end

    local function getEggWorldPosition(model)
        local ok, position = pcall(function()
            if model:IsA("BasePart") then return model.Position end
            if model:IsA("Model") then return model:GetPivot().Position end
            local part = model:FindFirstChildWhichIsA("BasePart", true)
            return part and part.Position or nil
        end)
        if ok and position then return position end
        return nil, "The egg model has no usable world position."
    end

    ui.action(left, "Go to egg's map", "Go", function()
        local eggName = selectedEgg
        if not eggName then
            ctx.notify("Egg Automation", "Select an egg first.", "Warning")
            return
        end
        local definition = eggs and eggs[eggName]
        local rawRequiredMap = type(definition) == "table" and definition.requiredMap or nil
        local mapId = tonumber(rawRequiredMap)
        local mapController = controller("MapController")
        if not mapController then
            ctx.notify("Egg Automation", "MapController is unavailable.", "Error")
            return
        end
        -- The active Christmas 2026 event egg has no requiredMap field in
        -- List.Pets.Eggs. Resolve it to the game's dedicated Christmas Event map.
        local normalizedEggName = tostring(eggName):lower()
        local isChristmas2026 = normalizedEggName:find("christmas", 1, true)
            and normalizedEggName:find("2026", 1, true)
        if not mapId and isChristmas2026 then
            local eventMapId = MapNav.findMapId(mapController, "Christmas Event")
            if eventMapId ~= nil then mapId = eventMapId end
        end
        if not mapId then
            local resolvedId, reason = MapNav.findMapId(mapController, eggName)
            if resolvedId then
                mapId = resolvedId
            else
                local detail = "Selected=" .. tostring(eggName)
                    .. " | requiredMap=" .. tostring(rawRequiredMap)
                    .. " | map lookup=" .. tostring(reason)
                travelStatus.Text = "Invalid egg mapping"
                ctx.notify("Egg Automation", detail, "Warning")
                return
            end
        end
        travelRun += 1
        local thisRun = travelRun
        MapNav.clear()
        task.spawn(function()
            local info = MapNav.info(mapController, mapId)
            selectedMap.Text = tostring(mapId) .. " · " .. info.name
            if not info.current then
                if info.available == false then
                    travelStatus.Text = "Map locked"
                    ctx.notify("Egg Automation", info.name .. " is not unlocked on your account.", "Warning")
                    return
                end
                travelStatus.Text = "Activating native teleport: " .. info.name
                local activated, activationMessage = MapNav.activate(info, mapController, mapId)
                if not activated then
                    travelStatus.Text = "Native teleport unavailable"
                    ctx.notify("Egg Automation", activationMessage, "Warning")
                    return
                end
                ctx.notify("Egg Automation", "Native teleport requested: " .. info.name, "Info")
                local deadline = os.clock() + 25
                repeat
                    task.wait(0.25)
                    if thisRun ~= travelRun then return end
                    info = MapNav.info(mapController, mapId)
                until info.current or os.clock() > deadline
                if not info.current then
                    travelStatus.Text = "Teleport not confirmed"
                    ctx.notify("Egg Automation", "The game's native button was activated, but the map did not change. Check whether " .. info.name .. " is unlocked and try again.", "Warning")
                    return
                end
            end
            travelStatus.Text = "On map: " .. info.name
            ctx.notify("Egg Automation", "You are on " .. info.name .. ". Now press Travel to selected egg.", "Success")
        end)
    end, { icon = "map", desc = "Activates the selected map's real native Teletransportarse button, then verifies the map change.", width = 76 })

    ui.action(left, "Travel to selected egg", "Travel", function()
        local eggName = selectedEgg
        if not eggName then
            ctx.notify("Egg Automation", "Select an egg first.", "Warning")
            return
        end
        travelRun += 1
        local thisRun = travelRun
        task.spawn(function()
            travelStatus.Text = "Finding " .. eggName .. "..."
            local model, why = findSelectedEggModel(eggName)
            if not model then
                travelStatus.Text = "Egg not loaded"
                ctx.notify("Egg Automation", short(why), "Warning")
                return
            end
            local target, positionWhy = getEggWorldPosition(model)
            if not target then
                travelStatus.Text = "Position unavailable"
                ctx.notify("Egg Automation", short(positionWhy), "Error")
                return
            end
            local character = player.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local rootPart = character and character:FindFirstChild("HumanoidRootPart")
            if not humanoid or not rootPart then
                travelStatus.Text = "Character unavailable"
                ctx.notify("Egg Automation", "Your character is not ready. Respawn and try again.", "Warning")
                return
            end
            local destination = target + Vector3.new(0, 3, 0)
            local distance = (rootPart.Position - target).Magnitude
            if distance <= 12 then
                travelStatus.Text = "Already in range"
                ctx.notify("Egg Automation", eggName .. " is already within hatch range.", "Success")
                return
            end
            travelStatus.Text = "Pathfinding to " .. eggName .. "..."
            local PathfindingService = game:GetService("PathfindingService")
            local path = PathfindingService:CreatePath({
                AgentRadius = 2,
                AgentHeight = 5,
                AgentCanJump = true
            })
            local computed, computeError = pcall(function()
                path:ComputeAsync(rootPart.Position, destination)
            end)
            if thisRun ~= travelRun then return end
            if not computed or path.Status ~= Enum.PathStatus.Success then
                travelStatus.Text = "No reachable path"
                ctx.notify("Egg Automation", "The selected egg is not reachable from this map by normal movement. " .. short(computeError or path.Status), "Warning")
                return
            end
            local waypoints = path:GetWaypoints()
            for index, waypoint in ipairs(waypoints) do
                if thisRun ~= travelRun then return end
                if not humanoid.Parent or not rootPart.Parent then
                    travelStatus.Text = "Character changed"
                    return
                end
                if waypoint.Action == Enum.PathWaypointAction.Jump then
                    humanoid.Jump = true
                end
                humanoid:MoveTo(waypoint.Position)
                local reached = humanoid.MoveToFinished:Wait()
                if not reached then
                    travelStatus.Text = "Path interrupted"
                    ctx.notify("Egg Automation", "Movement stopped before reaching " .. eggName .. ". Try again from a closer location.", "Warning")
                    return
                end
                travelStatus.Text = "Moving " .. tostring(index) .. "/" .. tostring(#waypoints)
            end
            if thisRun ~= travelRun then return end
            local finalDistance = (rootPart.Position - target).Magnitude
            if finalDistance <= 14 then
                travelStatus.Text = "Arrived near " .. eggName
                ctx.notify("Egg Automation", "Reached " .. eggName .. ". You can now enable the game's Auto Hatch.", "Success")
            else
                travelStatus.Text = "Reached path end (" .. math.floor(finalDistance) .. " studs away)"
                ctx.notify("Egg Automation", "Path ended before hatch range. The game may require a map entrance or its own travel system.", "Warning")
            end
        end)
    end, { icon = "navigation", desc = "Finds the selected egg in the loaded world and walks to it using Roblox pathfinding. It does not teleport across maps.", width = 76 })

    ui.action(left, "Stop egg travel", "Stop", function()
        MapNav.clear()
        travelRun += 1
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local rootPart = character and character:FindFirstChild("HumanoidRootPart")
        if humanoid and rootPart then
            pcall(function() humanoid:MoveTo(rootPart.Position) end)
        end
        travelStatus.Text = "Travel stopped"
        ctx.notify("Egg Automation", "Egg travel stopped.", "Info")
    end, { icon = "square", desc = "Cancels the current egg travel route.", width = 76 })

    local function findNativeAutoButton()
        local ok, button = pcall(function()
            local root = player.PlayerGui.MainUI.Menus.EggDisplayFrame.Main.Buttons
            local auto = root:FindFirstChild("Auto")
            local click = auto and auto:FindFirstChild("Click")
            if click and click:IsA("GuiButton") and click.Visible and click.Active then
                return click
            end
            return nil
        end)
        return ok and button or nil
    end

    local function nativeAutoConnectionSummary()
        local button = findNativeAutoButton()
        if not button then return "Auto button unavailable" end
        if type(getconnections) ~= "function" then return "getconnections unsupported" end
        local out = {}
        for _, signalName in ipairs({"Activated", "MouseButton1Click"}) do
            local ok, signal = pcall(function() return button[signalName] end)
            if ok and signal then
                local listOk, connections = pcall(getconnections, signal)
                if listOk and type(connections) == "table" then
                    for index, connection in ipairs(connections) do
                        local fn = connection and (connection.Function or connection.Functions)
                        local detail = signalName .. "#" .. tostring(index)
                            .. " enabled=" .. tostring(connection and connection.Enabled ~= false)
                        if type(fn) == "function" then
                            if debug and type(debug.info) == "function" then
                                local infoOk, source, line = pcall(debug.info, fn, "sl")
                                if infoOk then detail = detail .. " source=" .. tostring(source) .. ":" .. tostring(line) end
                            end
                            if debug and type(debug.getconstants) == "function" then
                                local constOk, constants = pcall(debug.getconstants, fn)
                                if constOk and type(constants) == "table" then
                                    local names = {}
                                    for _, value in ipairs(constants) do
                                        if type(value) == "string" and #value < 64 then
                                            names[#names + 1] = value
                                        end
                                        if #names >= 18 then break end
                                    end
                                    detail = detail .. " constants=[" .. table.concat(names, ",") .. "]"
                                end
                            end
                            if debug and type(debug.getupvalue) == "function" then
                                local ups = {}
                                for n = 1, 8 do
                                    local okUp, a, b = pcall(debug.getupvalue, fn, n)
                                    if not okUp or (a == nil and b == nil) then break end
                                    local value = type(a) == "string" and b or a
                                    local name = type(a) == "string" and a or (type(b) == "string" and b or ("upvalue" .. n))
                                    local kind = typeof(value)
                                    ups[#ups + 1] = tostring(name) .. ":" .. tostring(kind)
                                end
                                detail = detail .. " upvalues=[" .. table.concat(ups, ",") .. "]"
                            end
                        else
                            detail = detail .. " callback unavailable"
                        end
                        out[#out + 1] = detail
                    end
                else
                    out[#out + 1] = signalName .. ": connection list unavailable"
                end
            end
        end
        return #out > 0 and table.concat(out, " || ") or "No callbacks found"
    end

    local autoBusy = false
    ui.action(left, "Toggle native Auto Hatch", "Toggle", function()
        if autoBusy then return end
        autoBusy = true
        task.spawn(function()
            local done, problem = pcall(function()
                local function say(msg, kind) ctx.notify("Egg Automation", msg, kind) end
                local E, why = controller("EggController")
                if not E then say("EggController unavailable: " .. short(why), "Error") return end
                currentController, controllerError = E, nil

                local function state()
                    local good, value = pcall(function() return E:isAutoHatching() end)
                    if good then return value and true or false end
                    return nil
                end
                local before = state()
                if before == nil then say("Cannot read Auto Hatch state.", "Error") return end

                local egg
                pcall(function() egg = E:getCurrentEgg() end)
                if not before and (type(egg) ~= "string" or egg == "") then
                    say("Stand near an egg first.", "Warning")
                    return
                end

                local function onScreen(object)
                    while object do
                        if object:IsA("GuiObject") and not object.Visible then return false end
                        if object:IsA("ScreenGui") then return object.Enabled end
                        object = object.Parent
                    end
                    return false
                end

                local button
                if before then
                    -- The game may show a separate stop control while hatching.
                    for _, object in ipairs(player.PlayerGui:GetDescendants()) do
                        if object:IsA("GuiButton")
                            and (object.Name:lower():find("stopautohatch", 1, true)
                                or object.Parent.Name:lower():find("stopautohatch", 1, true))
                            and onScreen(object) then
                            button = object
                            break
                        end
                    end
                end
                button = button or findNativeAutoButton()
                if not button then say("Open the in-game Egg Display first.", "Warning") return end

                local function connectionsOf(name)
                    if type(getconnections) ~= "function" then return nil end
                    local good, list = pcall(function() return getconnections(button[name]) end)
                    if good and type(list) == "table" then return list end
                    return nil
                end

                local function fire(name)
                    if type(firesignal) == "function" then
                        if pcall(function() firesignal(button[name]) end) then return true end
                    end
                    local sent = false
                    for _, connection in ipairs(connectionsOf(name) or {}) do
                        local good = pcall(function() connection:Fire() end)
                        if not good then good = pcall(function() connection.Function() end) end
                        sent = sent or good
                    end
                    return sent
                end

                -- One signal at a time, checking the real state, to avoid double toggles.
                local report = {}
                for _, name in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down", "TouchTap" }) do
                    local list = connectionsOf(name)
                    report[#report + 1] = name .. "=" .. (list and tostring(#list) or "?")
                    if (not list or #list > 0) and fire(name) then
                        if name == "MouseButton1Down" then
                            task.wait(0.1)
                            fire("MouseButton1Up")
                        end
                        for _ = 1, 15 do
                            task.wait(0.1)
                            local now = state()
                            if now ~= nil and now ~= before then
                                hatchState.Text = now and "Active" or "Inactive"
                                say(now and ("Auto Hatch started (" .. name .. ").") or ("Auto Hatch stopped (" .. name .. ")."), "Success")
                                return
                            end
                        end
                    end
                end
                local began = connectionsOf("InputBegan")
                report[#report + 1] = "InputBegan=" .. (began and tostring(#began) or "?")
                report[#report + 1] = "firesignal=" .. tostring(type(firesignal) == "function")
                say("No change. " .. table.concat(report, ", "), "Warning")
            end)
            autoBusy = false
            if not done then ctx.notify("Egg Automation", "Auto Hatch error: " .. short(problem), "Error") end
        end)
    end, { icon = "play", desc = "Uses the game's own Auto button. No direct remotes.", width = 76 })

    ui.action(left, "Inspect egg APIs", "Inspect", function()
        local E, why = controller("EggController")
        local fresh, eggWhy = eggList()
        if not E then ctx.notify("Egg Automation", short(why), "Error") return end
        currentController, controllerError = E, nil
        eggs = fresh or eggs
        eggOptions, eggOptionLookup = eggOptionsWithCosts(eggs)
        renderEggs(E, eggs)
        nativeControl.Text = nativeAutoButtonSummary()
        addStatus(ui, right, "Native Auto button candidates", nativeControl.Text, "activity")
        if not fresh then addStatus(ui, right, "Egg definitions error", short(eggWhy), "alert-circle") end
        addStatus(ui, right, "openEgg internals", functionConstantSummary(E, "openEgg"), "code")

        addStatus(ui, right, "openEgg source availability", functionSourceSummary(E, "openEgg"), "code")
        addStatus(ui, right, "openEgg expanded constants / protos", expandedFunctionInternals(E, "openEgg"), "code")
        addStatus(ui, right, "autoHatch expanded constants / protos", expandedFunctionInternals(E, "autoHatch"), "code")
        addStatus(ui, right, "teleportToEgg expanded constants / protos", expandedFunctionInternals(E, "teleportToEgg"), "code")
        addStatus(ui, right, "getEggModel expanded constants / protos", expandedFunctionInternals(E, "getEggModel"), "code")
        addStatus(ui, right, "Egg definition schema sample", eggDefinitionSample(eggs), "database")
        addStatus(ui, right, "Native button connection counts", eggButtonConnectionSummary(), "activity")
        addStatus(ui, right, "Egg network object names", eggOpenRemoteSummary(), "network")
        addStatus(ui, right, "World / map travel API discovery", travelApiDiscoverySummary(), "map")
        addStatus(ui, right, "autoHatch internals", functionConstantSummary(E, "autoHatch"), "code")
        addStatus(ui, right, "autoHatch dependencies", functionUpvalueSummary(E, "autoHatch"), "code")
        addStatus(ui, right, "autoHatch source", functionSourceSummary(E, "autoHatch"), "code")
        addStatus(ui, right, "getOpenParams source", functionSourceSummary(E, "getOpenParams"), "code")
        addStatus(ui, right, "getClosestEgg source", functionSourceSummary(E, "getClosestEgg"), "code")
        addStatus(ui, right, "canStartHatching internals", functionConstantSummary(E, "canStartHatching"), "code")
        addStatus(ui, right, "canStartHatching dependencies", functionUpvalueSummary(E, "canStartHatching"), "code")
        addStatus(ui, right, "getOpenParams internals", functionConstantSummary(E, "getOpenParams"), "code")
        addStatus(ui, right, "getOpenParams dependencies", functionUpvalueSummary(E, "getOpenParams"), "code")
        addStatus(ui, right, "inputs internals", functionConstantSummary(E, "inputs"), "code")
        addStatus(ui, right, "isAutoHatching internals", functionConstantSummary(E, "isAutoHatching"), "code")
        addStatus(ui, right, "getCurrentEgg internals", functionConstantSummary(E, "getCurrentEgg"), "code")
        addStatus(ui, right, "Native egg UI candidates", nativeControl.Text, "activity")
        addStatus(ui, right, "teleportToEgg signature", methodSignature(E, "teleportToEgg"), "code")
        addStatus(ui, right, "teleportToEgg internals", functionConstantSummary(E, "teleportToEgg"), "code")
        addStatus(ui, right, "teleportToEgg dependencies", functionUpvalueSummary(E, "teleportToEgg"), "code")
        addStatus(ui, right, "teleportToEgg source", functionSourceSummary(E, "teleportToEgg"), "code")
        addStatus(ui, right, "getEggModel signature", methodSignature(E, "getEggModel"), "code")
        addStatus(ui, right, "getEggModel internals", functionConstantSummary(E, "getEggModel"), "code")
        addStatus(ui, right, "getEggModel dependencies", functionUpvalueSummary(E, "getEggModel"), "code")
        addStatus(ui, right, "getEggModel source", functionSourceSummary(E, "getEggModel"), "code")
        addStatus(ui, right, "getLuckyEggPosition signature", methodSignature(E, "getLuckyEggPosition"), "code")
        addStatus(ui, right, "getLuckyEggPosition internals", functionConstantSummary(E, "getLuckyEggPosition"), "code")
        addStatus(ui, right, "inputs dependencies", functionUpvalueSummary(E, "inputs"), "code")
        addStatus(ui, right, "inputs dependency structure", functionUpvalueShapeSummary(E, "inputs"), "code")
        addStatus(ui, right, "teleport dependency structure", functionUpvalueShapeSummary(E, "teleportToEgg"), "code")
        addStatus(ui, right, "getEggModel dependency structure", functionUpvalueShapeSummary(E, "getEggModel"), "code")
        addStatus(ui, right, "Native EggDisplay controls", nativeEggControlsSummary(), "activity")
        addStatus(ui, right, "Native Egg Buttons tree", nativeEggButtonsSummary(), "activity")
        addStatus(ui, right, "Auto button callback internals", nativeAutoConnectionSummary(), "code")
        addStatus(ui, right, "Egg / hatch network objects", scanEggNetworkObjects(), "network")
        addStatus(ui, right, "EggController KnitStart constants", functionConstantSummary(E, "KnitStart"), "code")
        addStatus(ui, right, "EggController KnitStart dependencies", functionUpvalueShapeSummary(E, "KnitStart"), "code")
        addStatus(ui, right, "EggController inputs signature", methodSignature(E, "inputs"), "code")
        addStatus(ui, right, "EggController tweenInputButton signature", methodSignature(E, "tweenInputButton"), "code")
        addStatus(ui, right, "EggController tweenInputButton constants", functionConstantSummary(E, "tweenInputButton"), "code")
        addStatus(ui, right, "inputs source", functionSourceSummary(E, "inputs"), "code")
        local copied = copyDiagnosticsNow(ctx, right, "Eggs")
        if copied then
            ctx.notify("Egg Automation", "Scan complete; diagnostics copied. Paste the report here.", "Success")
        else
            ctx.notify("Egg Automation", "Scan complete, but clipboard copy failed. Use Copy Diagnostics in the right panel and check its message.", "Warning")
        end
    end, { icon = "scan", desc = "Refreshes egg definitions and safe controller state; does not hatch or spend currency.", width = 76 })
    ui.info(left, "Safety", "Auto uses the game's native button. Egg selection remains informational; travel and opening are not triggered.", "shield")
end

scanEggNetworkObjects = function()
    local roots = { ReplicatedStorage }
    local scripts = player:FindFirstChild("PlayerScripts")
    if scripts then roots[#roots + 1] = scripts end
    local patterns = {"egg", "hatch", "pet", "open", "luck", "auto"}
    local remotes, modules, scanned, seen = {}, {}, 0, {}
    for _, root in ipairs(roots) do
        local ok, descendants = pcall(function() return root:GetDescendants() end)
        if ok and type(descendants) == "table" then
            for _, object in ipairs(descendants) do
                scanned += 1
                local readOk, name, className, fullName = pcall(function()
                    return object.Name, object.ClassName, object:GetFullName()
                end)
                if readOk and type(name) == "string" then
                    local low, relevant = name:lower(), false
                    for _, pattern in ipairs(patterns) do
                        if low:find(pattern, 1, true) then relevant = true break end
                    end
                    if relevant then
                        local entry = tostring(className) .. " " .. tostring(fullName)
                        local isRemote = className == "RemoteEvent" or className == "RemoteFunction"
                            or className == "UnreliableRemoteEvent"
                        local isModule = className == "ModuleScript"
                        local key = (isRemote and "R" or "M") .. entry
                        if (isRemote or isModule) and not seen[key] then
                            seen[key] = true
                            local target = isRemote and remotes or modules
                            target[#target + 1] = entry
                        end
                    end
                end
            end
        end
    end
    table.sort(remotes)
    table.sort(modules)
    local function compact(items, limit)
        local out = {}
        for i = 1, math.min(#items, limit) do out[#out + 1] = items[i] end
        if #items > limit then out[#out + 1] = "... +" .. tostring(#items-limit) .. " more" end
        return #items > 0 and table.concat(out, " || ") or "none found"
    end
    return "scanned=" .. tostring(scanned)
        .. " | remotes(" .. tostring(#remotes) .. "): " .. compact(remotes, 45)
        .. " | modules(" .. tostring(#modules) .. "): " .. compact(modules, 25)
end

local scanProgressionNetworkObjects

local function eggIndexCompletionSummary(data, definitions)
    if type(data) ~= "table" or type(data.index) ~= "table" then return "Player Index unavailable", "No Index data" end
    if type(definitions) ~= "table" then return "Egg catalog unavailable", "No egg definitions" end
    local index = data.index
    local catalog, seen = {}, {}
    for eggName, definition in pairs(definitions) do
        if type(definition) == "table" and type(definition.pets) == "table" then
            for key, value in pairs(definition.pets) do
                local petName = type(key) == "string" and key or (type(value) == "string" and value or nil)
                if petName and petName ~= "" and not seen[petName:lower()] then
                    seen[petName:lower()] = true
                    catalog[#catalog + 1] = { name = petName, egg = tostring(eggName) }
                end
            end
        end
    end
    table.sort(catalog, function(a, b) return a.name:lower() < b.name:lower() end)
    local owned, missing = 0, {}
    for _, pet in ipairs(catalog) do
        local prefix, found = pet.name:lower(), false
        for indexKey, value in pairs(index) do
            if value ~= nil and value ~= false and type(indexKey) == "string" then
                local key = indexKey:lower()
                if key == prefix or key:sub(1, #prefix + 1) == prefix .. ":" then found = true break end
            end
        end
        if found then owned += 1 else missing[#missing + 1] = pet.name end
    end
    local total = #catalog
    local percent = total > 0 and math.floor((owned / total) * 100 + 0.5) or 0
    local headline = tostring(owned) .. "/" .. tostring(total) .. " catalog pets registered (" .. tostring(percent) .. "%)"
    local preview = #missing > 0 and table.concat(missing, ", ", 1, math.min(#missing, 35)) or "None — egg catalog fully matched"
    if #missing > 35 then preview = preview .. " ... +" .. tostring(#missing - 35) .. " more" end
    return headline, preview
end
local function buildIndex(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Index Assistant", "book_open")
    local playerStatus = ui.info(left, "Player data", "Checking...", "database")

    local function renderIndex(fresh)
        if not fresh then return end
        playerStatus.Text = "Connected"
        local fields = sortedKeys(fresh)
        local matched = {}
        for _, key in ipairs(fields) do
            local low = key:lower()
            if low:find("pet", 1, true) or low:find("index", 1, true) or low:find("discover", 1, true) then
                matched[#matched + 1] = key
            end
        end
        addStatus(ui, right, "Collection fields detected", tostring(#matched), "database")
        for _, key in ipairs({
            "index", "claimedIndexRewards", "archivedPets", "equippedPets",
            "equippedPetTeams", "christmaxIndex", "christmas2026PetsEquipped",
        }) do
            if fresh[key] ~= nil then
                if key == "index" then
                    addStatus(ui, right, key .. " sample", keyPreview(fresh[key], 5), "list")
                else
                    local count, sampleShape = 0, nil
                    if type(fresh[key]) == "table" then
                        for _, entry in pairs(fresh[key]) do
                            count += 1
                            if key ~= "equippedPetTeams" and not sampleShape and type(entry) == "table" then
                                sampleShape = table.concat(sortedKeys(entry), ",")
                            end
                        end
                    end
                    addStatus(ui, right, key .. " summary", tostring(count) .. " entries" .. (sampleShape and ("; pet fields: " .. sampleShape) or ""), "list")
                end
            end
        end
        addStatus(ui, right, "Index-related fields", table.concat(matched, ", "), "book_open")
        local definitions = eggList()
        local coverage, missing = eggIndexCompletionSummary(fresh, definitions)
        addStatus(ui, right, "Egg catalog coverage", coverage, "book_open")
        addStatus(ui, right, "Missing catalog pets (first 35)", missing, "list")
        addStatus(ui, right, "Index controller APIs", scanControllerMethods({ "index", "pet", "collection", "reward" }), "code")
        addStatus(ui, right, "Index reward remotes / modules", scanProgressionNetworkObjects(), "network")
    end

    local data, why = readData()
    if data then renderIndex(data)
    else
        playerStatus.Text = short(why)
        addStatus(ui, right, "Index data", "Unavailable", "alert-circle")
    end

    ui.action(left, "Inspect Index APIs", "Inspect", function()
        local fresh, err = readData()
        if not fresh then ctx.notify("Index Assistant", short(err), "Error") return end
        renderIndex(fresh)
        local definitions, eggErr = eggList()
        addStatus(ui, right, "Egg-to-Index mapping", indexEggMappingSummary(fresh, definitions), "search")
        local petController = controller("PetController")
        addStatus(ui, right, "PetController requestPets", functionConstantSummary(petController, "requestPets"), "code")
        copyDiagnosticsNow(ctx, right, "Index")
        ctx.notify("Index Assistant", "Read-only Index schema scan complete", "Success")
    end, { icon = "scan", desc = "Samples Index and claimed-reward shapes and lists matching controller APIs.", width = 76 })
    ui.info(left, "Safety", "Read-only scan. No pets are equipped, deleted, traded, or rewards claimed.", "shield")
end

scanProgressionNetworkObjects = function()
    local roots = {}
    local rootOk, root = pcall(function() return ReplicatedStorage end)
    if rootOk and root then roots[#roots + 1] = root end
    local playerScriptsOk, playerScripts = pcall(function() return player:FindFirstChild("PlayerScripts") end)
    if playerScriptsOk and playerScripts then roots[#roots + 1] = playerScripts end

    local patterns = { "rebirth", "prestige", "quest", "upgrade", "progress", "world", "rank", "level", "reward", "claim", "angel", "miner", "fishing" }
    local remotes, modules, scanned = {}, {}, 0
    local seen = {}
    for _, rootNode in ipairs(roots) do
        local descendantsOk, descendants = pcall(function() return rootNode:GetDescendants() end)
        if descendantsOk and type(descendants) == "table" then
            for _, object in ipairs(descendants) do
                scanned += 1
                local ok, name, className, fullName = pcall(function()
                    return object.Name, object.ClassName, object:GetFullName()
                end)
                if ok and type(name) == "string" then
                    local low = name:lower()
                    local relevant = false
                    for _, pattern in ipairs(patterns) do
                        if low:find(pattern, 1, true) then relevant = true break end
                    end
                    if relevant then
                        local isRemote = className == "RemoteEvent" or className == "RemoteFunction"
                            or className == "UnreliableRemoteEvent" or className == "BindableEvent"
                            or className == "BindableFunction"
                        local isModule = className == "ModuleScript"
                        local entry = tostring(className) .. " " .. tostring(fullName)
                        if isRemote and not seen["R" .. entry] then
                            seen["R" .. entry] = true
                            remotes[#remotes + 1] = entry
                        elseif isModule and not seen["M" .. entry] then
                            seen["M" .. entry] = true
                            modules[#modules + 1] = entry
                        end
                    end
                end
            end
        end
    end
    table.sort(remotes)
    table.sort(modules)
    local function compact(items, limit)
        local out = {}
        for i = 1, math.min(#items, limit) do out[#out + 1] = items[i] end
        if #items > limit then out[#out + 1] = "... +" .. tostring(#items - limit) .. " more" end
        return #items > 0 and table.concat(out, " || ") or "No matching objects found"
    end
    return "Objects scanned=" .. tostring(scanned)
        .. " | Remotes (" .. tostring(#remotes) .. "): " .. compact(remotes, 35)
        .. " | ModuleScripts (" .. tostring(#modules) .. "): " .. compact(modules, 25)
        .. " | READ-ONLY: no remote or function was invoked"
end

local function buildProgression(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Progression Assistant", "trending_up")
    local important = {
        "rebirths", "selectedAutoRebirth", "isAutoRebirthing", "currentFishingWorld",
        "angelQuestTier", "minerQuestTier", "questMachineXp", "season10Rebirths",
        "christmasRebirths", "easterRebirths", "halloweenRebirths",
        "eventRebirths250M", "libraryRebirths", "snowmanRebirths2026",
    }

    local function renderProgress(data)
        local total, shown = 0, 0
        for _, key in ipairs(sortedKeys(data)) do
            local low = key:lower()
            if low:find("upgrade", 1, true) or low:find("rebirth", 1, true)
                or low:find("world", 1, true) or low:find("quest", 1, true) then
                total += 1
            end
        end
        addStatus(ui, right, "Progress fields detected", tostring(total), "list")
        for _, key in ipairs(important) do
            if data[key] ~= nil then
                addStatus(ui, right, key, valueSummary(data[key]), "activity")
                shown += 1
            end
        end
        addStatus(ui, right, "Key progress values", tostring(shown) .. " summarized", "trending_up")
        addStatus(ui, right, "Quest / rebirth controller APIs",
            scanControllerMethods({ "quest", "rebirth", "upgrade", "angel", "miner", "progress" }), "code")
        addStatus(ui, right, "Progression methods across all controllers",
            scanProgressionMethodsAcrossControllers(), "scan")
        addStatus(ui, right, "Progression remotes and modules",
            scanProgressionNetworkObjects(), "network")
    end

    local initial, initialError = readData()
    if initial then renderProgress(initial)
    else addStatus(ui, right, "Progress data", short(initialError), "alert-circle") end

    ui.action(left, "Inspect progression APIs + network", "Inspect", function()
        local data, why = readData()
        if not data then ctx.notify("Progression", short(why), "Error") return end
        renderProgress(data)
        copyDiagnosticsNow(ctx, right, "Progression")
        ctx.notify("Progression", "Read-only API and network scan complete. No remotes invoked.", "Success")
    end, { icon = "scan", desc = "Refreshes progress fields, controller methods, RemoteEvents, RemoteFunctions and ModuleScripts. Read-only; never invokes remotes.", width = 76 })
    ui.info(left, "Safety", "Read-only scan. No rebirth, upgrade, quest completion, or reward claim is triggered.", "shield")
end

local function buildMining(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Automation", "pickaxe")
    local mineStatus = ui.info(left, "Auto Mine", "OFF", "pickaxe")
    local treeStatus = ui.info(left, "Auto Tree", "OFF", "tree-pine")
    local farmStatus = ui.info(left, "Auto Farm Claim", "OFF", "sprout")
    local autoMine, autoTree, autoFarm = false, false, false
    local function stopMine()
        autoMine = false
        local O = controller("OreController")
        if O then
            if O._currentOre then
                pcall(function() O:cancelAutoDamageOre() end)
            else
                O._selectedOre = nil
                local character = player.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                local root = character and character:FindFirstChild("HumanoidRootPart")
                if humanoid and root then humanoid:MoveTo(root.Position) end
            end
        end
        mineStatus.Text = "OFF"
    end
    local function stopTree()
        autoTree = false
        local T = controller("TreeController")
        if T then pcall(function() T:cancelAutoDamageTree() end) end
        treeStatus.Text = "OFF"
    end
    local function stopFarm()
        autoFarm = false
        farmStatus.Text = "OFF"
    end
    ui.toggle(left, "Auto Mine", "Mines the nearest loaded ore using RCU's native OreController. Requires an equipped pickaxe.", false, function(enabled)
        if not enabled then stopMine() return end
        local O, why = controller("OreController")
        local data = readData()
        if not O or not data then
            mineStatus.Text = "Unavailable"
            ctx.notify("Auto Mine", short(why or "Player data unavailable"), "Error")
            return
        end
        if not data.isPickaxeEquipped then
            mineStatus.Text = "Equip a pickaxe"
            ctx.notify("Auto Mine", "Equip your pickaxe in RCU first.", "Warning")
            return
        end
        autoMine = true
        mineStatus.Text = "ON · searching"
        task.spawn(function()
            while autoMine and player.Parent do
                local character = player.Character
                local root = character and character:FindFirstChild("HumanoidRootPart")
                local current = O._currentOre
                if current and not current.Parent then
                    O._currentOre, O._selectedOre = nil, nil
                    current = nil
                end
                if not current and root then
                    local best, bestDistance
                    for _, candidate in ipairs(CollectionService:GetTagged("Ore")) do
                        if candidate:IsDescendantOf(workspace) and candidate.PrimaryPart then
                            local ok, strong = pcall(function() return O:isStrongEnough(candidate) end)
                            if ok and strong then
                                local distance = (candidate.PrimaryPart.Position - root.Position).Magnitude
                                if not bestDistance or distance < bestDistance then best, bestDistance = candidate, distance end
                            end
                        end
                    end
                    if best then
                        local ok, err = pcall(function() O:moveToOre(best) end)
                        if not ok then
                            mineStatus.Text = "Error"
                            ctx.notify("Auto Mine", short(err), "Error")
                            stopMine()
                            break
                        end
                    else
                        mineStatus.Text = "ON · no eligible ore"
                    end
                elseif current then
                    mineStatus.Text = "ON · mining"
                end
                task.wait(0.8)
            end
        end)
    end, "pickaxe")
    ui.toggle(left, "Auto Tree", "Selects the nearest living tree and uses the game's native axe damage cycle. Requires an equipped axe.", false, function(enabled)
        if not enabled then stopTree() return end
        local T, why = controller("TreeController")
        local data = readData()
        if not T or not data then
            treeStatus.Text = "Unavailable"
            ctx.notify("Auto Tree", short(why or "Player data unavailable"), "Error")
            return
        end
        if not data.isAxeEquipped then
            treeStatus.Text = "Equip an axe"
            ctx.notify("Auto Tree", "Equip your axe in RCU first.", "Warning")
            return
        end
        autoTree = true
        treeStatus.Text = "ON · searching"
        task.spawn(function()
            while autoTree and player.Parent do
                local character = player.Character
                local root = character and character:FindFirstChild("HumanoidRootPart")
                local current = T._currentTree
                if current and not current.Parent then
                    T._currentTree, T._selectedTree = nil, nil
                    current = nil
                end
                if not current and root then
                    local best, bestDistance
                    local fresh = readData()
                    for _, candidate in ipairs(CollectionService:GetTagged("Tree")) do
                        if candidate:IsDescendantOf(workspace) and candidate:FindFirstChildWhichIsA("Model") then
                            local groupId, treeId = candidate:GetAttribute("groupId"), candidate:GetAttribute("treeId")
                            local record = fresh and fresh.trees and fresh.trees[groupId] and fresh.trees[groupId][treeId]
                            local ok, strong = pcall(function() return T:isStrongEnough(candidate) end)
                            if record and (tonumber(record.hp) or 0) > 0 and ok and strong then
                                local model = candidate:FindFirstChildWhichIsA("Model")
                                local part = model and model.PrimaryPart
                                if part then
                                    local distance = (part.Position - root.Position).Magnitude
                                    if not bestDistance or distance < bestDistance then best, bestDistance = candidate, distance end
                                end
                            end
                        end
                    end
                    if best then
                        local ok, err = pcall(function() T:moveToTree(best) end)
                        if not ok then
                            treeStatus.Text = "Error"
                            ctx.notify("Auto Tree", short(err), "Error")
                            stopTree()
                            break
                        end
                    else
                        treeStatus.Text = "ON · no eligible tree"
                    end
                elseif current then
                    treeStatus.Text = "ON · chopping"
                end
                task.wait(0.9)
            end
        end)
    end, "tree-pine")
    ui.toggle(left, "Auto Farm Claim", "Claims only unlocked farms whose native cooldown has finished and which are currently in range.", false, function(enabled)
        if not enabled then stopFarm() return end
        local F, why = controller("FarmController")
        local S, serviceWhy = service("FarmService")
        if not F or not S then
            farmStatus.Text = "Unavailable"
            ctx.notify("Auto Farm", short(why or serviceWhy or "Farm service unavailable"), "Error")
            return
        end
        autoFarm = true
        farmStatus.Text = "ON · checking plots"
        task.spawn(function()
            while autoFarm and player.Parent do
                local data = readData()
                if data and data.farms then
                    for _, plot in ipairs(CollectionService:GetTagged("Farm")) do
                        if not autoFarm then break end
                        if plot:IsDescendantOf(workspace) then
                            local id = plot:GetAttribute("farmId")
                            local owned = id and data.farms[id]
                            if owned then
                                local ok, eligible = pcall(function() return F:canUpdate(plot) end)
                                local okTime, remaining = pcall(function() return F:getTimeLeft(id) end)
                                if ok and eligible and okTime and tonumber(remaining) and remaining <= 0 then
                                    local claimed, result = pcall(function() return S:claim(id) end)
                                    if claimed and result == "success" then
                                        farmStatus.Text = "ON · claimed " .. tostring(id)
                                    elseif not claimed then
                                        farmStatus.Text = "ON · claim retry"
                                    end
                                end
                            end
                        end
                    end
                end
                task.wait(1.5)
            end
        end)
    end, "sprout")
    ctx.onUnload(function()
        stopMine()
        stopTree()
        stopFarm()
    end)
    addStatus(ui, right, "OreController", "Native moveToOre / autoDamageOre / cancelAutoDamageOre", "pickaxe")
    addStatus(ui, right, "TreeController", "Native moveToTree / autoDamageTree / cancelAutoDamageTree", "tree-pine")
    addStatus(ui, right, "FarmController", "Native cooldown + FarmService:claim", "sprout")
    ui.info(left, "Safety", "The switches do not buy upgrades or spend currencies. They do harvest available world resources and farm rewards while enabled.", "shield")
endlocal function buildDungeon(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Dungeon Automation", "castle")
    local state = ui.info(left, "Auto Dungeon", "Checking...", "activity")
    local D, why = controller("DungeonController")
    local function readDungeonData()
        local data = readData()
        if not data then return nil end
        return data
    end
    local initial = readDungeonData()
    local unlocked = initial and initial.dungeonUpgrades and initial.dungeonUpgrades.autoDungeon ~= nil
    local active = initial and initial.autoDungeon == true or false
    state.Text = unlocked and (active and "ON" or "OFF") or "Locked · upgrade required"
    if unlocked then
        ui.toggle(left, "Auto Dungeon", "Lets RCU automatically start the next dungeon after completion. This can consume dungeon tickets.", active, function(enabled)
            local fresh = readDungeonData()
            if not fresh then
                state.Text = "Data unavailable"
                ctx.notify("Auto Dungeon", "Could not verify your current dungeon setting.", "Error")
                return
            end
            if enabled and not (fresh.dungeonUpgrades and fresh.dungeonUpgrades.autoDungeon ~= nil) then
                state.Text = "Locked"
                ctx.notify("Auto Dungeon", "The Auto Dungeon upgrade is not unlocked.", "Warning")
                return
            end
            if fresh.autoDungeon ~= enabled then
                local ok, serviceObject = pcall(function() return service("DungeonService") end)
                if not ok or not serviceObject or not serviceObject.toggleAutoDungeon then
                    state.Text = "Unavailable"
                    ctx.notify("Auto Dungeon", "Native DungeonService toggle is unavailable.", "Error")
                    return
                end
                local fired, err = pcall(function() serviceObject.toggleAutoDungeon:Fire() end)
                if not fired then
                    state.Text = "Error"
                    ctx.notify("Auto Dungeon", short(err), "Error")
                    return
                end
            end
            task.spawn(function()
                local deadline = os.clock() + 4
                local confirmed
                repeat
                    task.wait(0.2)
                    local latest = readDungeonData()
                    if latest and latest.autoDungeon == enabled then confirmed = true break end
                until os.clock() >= deadline
                local latest = readDungeonData()
                state.Text = latest and (latest.autoDungeon and "ON" or "OFF") or "Unknown"
                if confirmed then
                    ctx.notify("Auto Dungeon", enabled and "Enabled. The game may spend tickets on future runs." or "Disabled.", "Success")
                else
                    ctx.notify("Auto Dungeon", "The server did not confirm the requested state.", "Warning")
                end
            end)
        end, "castle")
    end
    addStatus(ui, right, "DungeonController", D and "Loaded" or short(why), "activity")
    addStatus(ui, right, "Current run", initial and tostring(initial.isInDungeon == true) or "Unknown", "castle")
    addStatus(ui, right, "Auto Dungeon upgrade", unlocked and "Unlocked" or "Locked", "shield")
    ui.info(left, "Ticket protection", "Auto Dungeon is intentionally opt-in. It may consume tickets after each completed run.", "shield")
endlocal function buildEvents(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Event Manager", "calendar_days")
    ui.action(left, "Check event data", "Scan", function()
        local vars, why = shared("Variables")
        if type(vars) ~= "table" then
            addStatus(ui, right, "Event variables", short(why), "calendar")
            ctx.notify("Events", "Event data unavailable", "Warning")
            return
        end
        local matches = {}
        for k, v in pairs(vars) do
            local low = tostring(k):lower()
            if low:find("event", 1, true) or low:find("season", 1, true) or low:find("limited", 1, true) then
                matches[#matches + 1] = tostring(k) .. "=" .. short(v)
            end
        end
        table.sort(matches)
        addStatus(ui, right, "Event-related variables", #matches > 0 and table.concat(matches, " | ") or "No event variables found", "list")
        addStatus(ui, right, "Event / season controller APIs", scanControllerMethods({ "event", "season", "reward", "quest" }), "code")
        addStatus(ui, right, "Event remotes / modules", scanProgressionNetworkObjects(), "network")
        copyDiagnosticsNow(ctx, right, "Events")
        ctx.notify("Events", "Read-only event scan complete", "Success")
    end, { icon = "scan", desc = "Reads game variables only; does not claim or spend event rewards.", width = 76 })
    addStatus(ui, left, "Status", "Event eggs and rewards will be enabled after live event schema verification.", "activity")
end

local function buildMarket(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Market & Minions", "store")
    local selectedLabel, selectedIndex = nil, nil
    local confirmAction, confirmUntil = nil, 0
    local minPricePercent = tonumber(ctx.settings.MarketMinPrice) or 50
    local minPrice = 0.5
    local status = ui.info(left, "Market status", "Not inspected", "store")
    local selection = ui.info(left, "Selected item", "None", "package")
    local safety = ui.info(right, "Sale protection", "Material reservation enabled", "shield")

    local function getMarketSnapshot()
        local data, why = readData()
        if not data then return nil, why end
        local market, marketWhy = shared("List.Village.VillageMarket")
        if type(market) ~= "table" then return nil, marketWhy or "Market list unavailable" end
        local util, utilWhy = shared("Util")
        if type(util) ~= "table" or not util.minionVillageUtils or not util.itemUtils then
            return nil, utilWhy or "Market utilities unavailable"
        end
        -- Knit is stored under ReplicatedStorage.Packages, not Shared.
        local okK, knitModule = pcall(function() return require(ReplicatedStorage.Packages.Knit) end)
        if not okK then return nil, tostring(knitModule) end
        local reserved = {}
        local function itemKey(item)
            return tostring(item:getClass()) .. ":" .. tostring(item:getName())
        end
        local buildings = shared("List.Buildings")
        if type(buildings) ~= "table" then return nil, "Cannot verify reserved building materials; selling disabled" end
        local countBuildings = 0
        for id, building in pairs(buildings) do
            if building.minionVillage then
                countBuildings = countBuildings + 1
                if not ((data.buildings or {})[id]) then
                    for _, item in pairs(building.required or {}) do reserved[itemKey(item)] = true end
                end
            end
        end
        if countBuildings == 0 then return nil, "Building requirements unavailable; selling disabled" end
        pcall(function()
            local upgrades = shared("List.Village.VillageUpgrades")
            for name, upgrade in pairs(upgrades) do
                local current = data.villageUpgrades and data.villageUpgrades[name] or 0
                local nextUpgrade = upgrade.upgrades[current + 1]
                if nextUpgrade and nextUpgrade.cost and nextUpgrade.cost:getName() ~= "villageCoins" then
                    reserved[itemKey(nextUpgrade.cost)] = true
                end
            end
        end)
        local now = knitModule.serverTimeNow
        local rows = {}
        for id, entry in pairs(market) do
            local item = entry.item
            if item then
                local amountItem = util.itemUtils.getItemFromNameAndClass(data, item:getName(), item:getClass())
                local amount = amountItem and amountItem:getAmount() or 0
                local okPrice, _, position = pcall(util.minionVillageUtils.getMarketPrice, id, now)
                rows[#rows + 1] = {
                    id = id, item = item, name = tostring(item:getName()),
                    class = tostring(item:getClass()), amount = tonumber(amount) or 0,
                    reserved = reserved[itemKey(item)] == true,
                    pricePosition = okPrice and tonumber(position) or nil,
                }
            end
        end
        table.sort(rows, function(a,b) return tostring(a.id) < tostring(b.id) end)
        return { data = data, rows = rows, market = market }
    end

    local snapshot, snapshotError = getMarketSnapshot()
    local optionMap, options = {}, {}
    if snapshot then
        for _, row in ipairs(snapshot.rows) do
            local label = tostring(row.id) .. " — " .. row.name
            optionMap[label] = row
            options[#options + 1] = label
        end
    end
    if #options == 0 then options = { "No market items available" } end

    ui.dropdown(left, "Market item", options, function(value)
        local row = optionMap[value]
        selectedLabel, selectedIndex = value, row and row.id or nil
        selection.Text = value
        confirmAction, confirmUntil = nil, 0
    end)

    local function renderMarket(snap)
        if not snap then return end
        local available, reservedCount = 0, 0
        for _, row in ipairs(snap.rows) do
            if row.amount > 0 and not row.reserved and row.pricePosition and row.pricePosition >= minPrice then
                available = available + 1
            end
            if row.reserved then reservedCount = reservedCount + 1 end
        end
        status.Text = tostring(#snap.rows) .. " listings | " .. tostring(available) .. " sellable above threshold"
        safety.Text = tostring(reservedCount) .. " listings protected as building/upgrade materials"
        if selectedIndex ~= nil then
            for _, row in ipairs(snap.rows) do
                if row.id == selectedIndex then
                    selection.Text = row.name .. " | qty " .. row.amount
                        .. " | price tier " .. tostring(row.pricePosition or "?")
                        .. (row.reserved and " | RESERVED" or "")
                    break
                end
            end
        end
    end

    if snapshot then renderMarket(snapshot) else status.Text = short(snapshotError) end
    ui.slider(left, "Minimum market price (%)", 0, 100, minPricePercent, function(value)
        minPricePercent = value
        minPrice = value / 100
        ctx.settings.MarketMinPrice = value
        ctx.save()
        if snapshot then renderMarket(snapshot) end
    end)

    ui.action(left, "Refresh market snapshot", "Refresh", function()
        local fresh, why = getMarketSnapshot()
        if not fresh then status.Text = short(why) ctx.notify("Market", tostring(why), "Error") return end
        snapshot = fresh
        renderMarket(snapshot)
        copyDiagnosticsNow(ctx, right, "Market")
        ctx.notify("Market", "Market and inventory refreshed; report copied if clipboard is available.", "Success")
    end, { icon = "refresh_cw", desc = "Rechecks inventory, market prices, and protected materials.", width = 76 })

    ui.action(left, "Sell selected item", "Sell", function()
        if selectedIndex == nil then ctx.notify("Market", "Select a market item first", "Warning") return end
        local fresh, why = getMarketSnapshot()
        if not fresh then ctx.notify("Market", tostring(why), "Error") return end
        snapshot = fresh
        local chosen
        for _, row in ipairs(fresh.rows) do if row.id == selectedIndex then chosen = row break end end
        if not chosen then ctx.notify("Market", "Selected listing no longer exists; refresh selection", "Warning") return end
        if chosen.reserved then ctx.notify("Market", "Sale blocked: item is reserved for a building or upgrade", "Warning") return end
        if chosen.amount <= 0 then ctx.notify("Market", "No inventory quantity available", "Warning") return end
        if not chosen.pricePosition or chosen.pricePosition < minPrice then
            ctx.notify("Market", "Sale blocked by minimum price threshold", "Warning") return
        end
        local key = tostring(chosen.id)
        if confirmAction ~= key or os.clock() > confirmUntil then
            confirmAction, confirmUntil = key, os.clock() + 8
            ctx.notify("Market", "Tap Sell again within 8 seconds to sell one listing", "Warning")
            return
        end
        confirmAction, confirmUntil = nil, 0
        local svc, err = service("MinionVillageService")
        if not svc or type(svc.sellMarketItem) ~= "function" then
            ctx.notify("Market", tostring(err or "sellMarketItem unavailable"), "Error")
            return
        end
        task.spawn(function()
            local ok, response, extra = pcall(function()
                local result = svc:sellMarketItem(chosen.id)
                if type(result) == "table" and result.await then
                    local values = table.pack(result:await())
                    if not values[1] then error(tostring(values[2])) end
                    return values[2], values[3]
                end
                return result
            end)
            if not ok then ctx.notify("Market", tostring(response), "Error") return end
            if response ~= true then
                ctx.notify("Market", "Server did not confirm sale: " .. tostring(response) .. " " .. tostring(extra), "Warning")
                return
            end
            task.wait(1)
            local after, afterError = getMarketSnapshot()
            if after then snapshot = after renderMarket(after) end
            ctx.notify("Market", after and "Server confirmed sale; inventory refreshed" or ("Sale returned true; refresh failed: " .. tostring(afterError)), after and "Success" or "Warning")
        end)
    end, { icon = "coins", desc = "Two taps within 8 seconds. Sells only the selected listing, never protected materials.", width = 76 })

    ui.info(left, "Minion pickup", "Manual two-tap confirmation; lowest tier first.", "hand")
    ui.action(left, "Inspect placed minions", "Inspect", function()
        local data, why = readData()
        if not data then ctx.notify("Pickup", tostring(why), "Error") return end
        local placed = data.minionVillagePlaced
        local ids = {}
        if type(placed) == "table" then
            for id, m in pairs(placed) do
                if type(m) == "table" then ids[#ids + 1] = { id = id, name = tostring(m.nm), tier = tonumber(tostring(m.nm):match("(%d+)$")) or 0, since = tonumber(m.since) or 0 } end
            end
        end
        table.sort(ids, function(a,b) if a.tier ~= b.tier then return a.tier < b.tier end if a.since ~= b.since then return a.since > b.since end return tostring(a.id) < tostring(b.id) end)
        addStatus(ui, right, "Placed minions", tostring(#ids), "users")
        addStatus(ui, right, "Next pickup", ids[1] and (ids[1].name .. " (tier " .. ids[1].tier .. ")") or "None", "hand")
        copyDiagnosticsNow(ctx, right, "Minions")
        ctx.notify("Pickup", "Placed-minion data refreshed; report copied if clipboard is available.", "Success")
    end, { icon = "scan", desc = "Read-only inventory inspection.", width = 76 })

    local confirmId, confirmAt = nil, 0
    ui.action(left, "Pick up one minion", "Pick Up", function()
        local data, why = readData()
        if not data then ctx.notify("Pickup", tostring(why), "Error") return end
        local placed = data.minionVillagePlaced
        if type(placed) ~= "table" then ctx.notify("Pickup", "Placed-minion data unavailable", "Warning") return end
        local ids = {}
        for id, m in pairs(placed) do
            if type(m) == "table" then ids[#ids + 1] = { id = id, tier = tonumber(tostring(m.nm):match("(%d+)$")) or 0, since = tonumber(m.since) or 0, name = tostring(m.nm) } end
        end
        table.sort(ids, function(a,b) if a.tier ~= b.tier then return a.tier < b.tier end if a.since ~= b.since then return a.since > b.since end return tostring(a.id) < tostring(b.id) end)
        local chosen = ids[1]
        if not chosen then ctx.notify("Pickup", "No placed minions found", "Info") return end
        if confirmId ~= chosen.id or os.clock() > confirmAt then
            confirmId, confirmAt = chosen.id, os.clock() + 8
            ctx.notify("Pickup", "Tap again within 8 seconds to pick up " .. chosen.name, "Warning")
            return
        end
        confirmId, confirmAt = nil, 0
        local svc, err = service("MinionVillageService")
        if not svc or type(svc.pickUpMinion) ~= "function" then ctx.notify("Pickup", tostring(err or "pickUpMinion unavailable"), "Error") return end
        task.spawn(function()
            local ok, response = pcall(function()
                local result = svc:pickUpMinion(chosen.id)
                if type(result) == "table" and result.await then
                    local values = table.pack(result:await())
                    if not values[1] then error(tostring(values[2])) end
                    return values[2]
                end
                return result
            end)
            if not ok then ctx.notify("Pickup", tostring(response), "Error") return end
            if response ~= true then ctx.notify("Pickup", "Server did not confirm pickup: " .. tostring(response), "Warning") return end
            task.wait(1)
            local fresh = readData()
            local stillThere = fresh and fresh.minionVillagePlaced and fresh.minionVillagePlaced[chosen.id] ~= nil
            ctx.notify("Pickup", stillThere and "Server returned true but minion still appears placed; verify in-game." or "Pickup confirmed by server and refreshed data.", stillThere and "Warning" or "Success")
        end)
    end, { icon = "hand", desc = "Two taps within 8 seconds. Picks up one lowest-tier placed minion only.", width = 76 })
end


-- Restored from RCU Minions v13 (rebirthchampions.lua).
-- Auto Click uses ClickController; planting uses the observed MinionVillageService;
-- farm collection walks the marked 4-corner plot in a zigzag. No pickup remote is called.
local function buildMinions(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Minions & Farm", "hand")
    local clickStatus = ui.info(left, "Auto Click", "OFF", "activity")
    local plantStatus = ui.info(left, "Planting", "Ready", "hand")
    local farmStatus = ui.info(left, "Farm route", "Corners 0/4", "map")
    local farmHelp = ui.info(left, "Corner order", "Mark the four plot corners clockwise, without crossing the order.", "activity")
    local clickController, clickActive, clickGeneration = nil, false, 0
    local plantBusy, autoPlant, plantFailures = false, false, 0
    local farmCorners, farmActive, farmGeneration = {}, false, 0
    local spacing = 6
    local cornerFile = "rcu_minions_" .. tostring(game.PlaceId) .. ".json"

    local function currentCharacter()
        local character = player.Character
        if not character then return nil end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        local root = character:FindFirstChild("HumanoidRootPart")
        if humanoid and root and humanoid.Health > 0 then return humanoid, root end
        return nil
    end

    local function loadCorners()
        if type(readfile) ~= "function" or type(isfile) ~= "function" then return end
        pcall(function()
            if not isfile(cornerFile) then return end
            local decoded = HttpService:JSONDecode(readfile(cornerFile))
            if type(decoded) ~= "table" then return end
            for i = 1, math.min(4, #decoded) do
                local p = decoded[i]
                if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) and tonumber(p[3]) then
                    farmCorners[#farmCorners + 1] = Vector3.new(p[1], p[2], p[3])
                end
            end
        end)
    end

    local function saveCorners()
        if type(writefile) ~= "function" then return end
        pcall(function()
            local out = {}
            for i, p in ipairs(farmCorners) do out[i] = { p.X, p.Y, p.Z } end
            writefile(cornerFile, HttpService:JSONEncode(out))
        end)
    end

    local function renderFarmStatus(message)
        if message then
            farmStatus.Text = message
        else
            farmStatus.Text = (farmActive and "RUNNING | " or "STOPPED | ")
                .. "Corners " .. tostring(#farmCorners) .. "/4 | spacing " .. tostring(spacing)
        end
    end

    local function getClickController()
        if clickController then return clickController end
        local ok, result = pcall(function()
            local module = player.PlayerScripts.Client.Controllers.ClickController
            local controllerObject = require(module)
            if type(controllerObject.canClick) ~= "function" then
                error("ClickController.canClick unavailable")
            end
            controllerObject:canClick()
            return controllerObject
        end)
        if ok then
            clickController = result
            return result
        end
        return nil, tostring(result)
    end

    local initialClickController = getClickController()
    if initialClickController then
        local stateOk, initialState = pcall(function()
            return initialClickController:getAutoClicker()
        end)
        if stateOk then
            clickActive = initialState == true
            clickStatus.Text = clickActive and "ON · native Auto Clicker" or "OFF"
        end
    end

    local function toggleAutoClick(enabled)
        local controllerObject, why = getClickController()
        if not controllerObject then
            clickStatus.Text = "Unavailable: " .. short(why)
            ctx.notify("Auto Click", short(why), "Error")
            return false
        end
        local allowedOk, allowed = pcall(function()
            return controllerObject:canAutoClick()
        end)
        if not allowedOk or not allowed then
            clickStatus.Text = "Locked · Auto Click upgrade required"
            ctx.notify("Auto Click", "Unlock the game's Auto Clicker upgrade or pass first.", "Warning")
            return false
        end
        local stateOk, current = pcall(function()
            return controllerObject:getAutoClicker()
        end)
        if not stateOk then
            clickStatus.Text = "State unavailable"
            ctx.notify("Auto Click", "Could not read the native Auto Clicker state.", "Error")
            return false
        end
        if current ~= enabled then
            local changed, changeError = pcall(function()
                controllerObject:setAutoClicker(enabled, false)
            end)
            if not changed then
                clickStatus.Text = "Error: " .. short(changeError)
                ctx.notify("Auto Click", short(changeError), "Error")
                return false
            end
        end
        local verifyOk, verified = pcall(function()
            return controllerObject:getAutoClicker()
        end)
        if not verifyOk or verified ~= enabled then
            clickStatus.Text = "Native state not confirmed"
            ctx.notify("Auto Click", "The native controller did not confirm the requested state.", "Warning")
            return false
        end
        clickActive = enabled
        clickStatus.Text = enabled and "ON · native Auto Clicker" or "OFF"
        ctx.notify("Auto Click", enabled and "Native Auto Clicker enabled." or "Native Auto Clicker disabled.", "Success")
        return true
    end

    local function minionTier(name)
        return tonumber(tostring(name):match("(%d+)$")) or 0
    end

    local function getMinionPlan()
        local data, why = readData()
        if not data then return nil, "Player data: " .. tostring(why) end
        local util, utilWhy = shared("Util")
        if type(util) ~= "table" or type(util.minionVillageUtils) ~= "table" then
            return nil, tostring(utilWhy or "Minion village utilities unavailable")
        end
        local U = util.minionVillageUtils
        if type(U.getSize) ~= "function" or type(U.canPlace) ~= "function" then
            return nil, "getSize/canPlace unavailable"
        end
        local plot
        local plotOk, plotResult = pcall(function()
            return CollectionService:GetTagged("MinionVillagePlot")[1]
        end)
        if plotOk then plot = plotResult end
        if not plot then return nil, "MinionVillagePlot not found" end

        local groups, total = {}, 0
        local inventory = data.inventory and data.inventory.minion
        if type(inventory) ~= "table" then return nil, "Minion inventory unavailable" end
        for id, item in pairs(inventory) do
            local amount = tonumber(item.am) or 1
            if item.nm and amount > 0 then
                local okSize, width, height = pcall(U.getSize, item.nm)
                if not okSize then return nil, "getSize failed: " .. tostring(width) end
                if type(width) ~= "number" then return nil, "Unknown minion size for " .. tostring(item.nm) end
                if type(height) ~= "number" then height = width end
                groups[#groups + 1] = {
                    id = id, name = tostring(item.nm), amount = amount,
                    tier = minionTier(item.nm), width = width, height = height,
                }
                total += amount
            end
        end
        table.sort(groups, function(a, b)
            if a.tier ~= b.tier then return a.tier > b.tier end
            if a.width * a.height ~= b.width * b.height then
                return a.width * a.height > b.width * b.height
            end
            return a.name < b.name
        end)
        local placed = {}
        for id, entry in pairs(data.minionVillagePlaced or {}) do placed[id] = entry end
        local virtual = setmetatable({ minionVillagePlaced = placed }, { __index = data })
        local grid = tonumber(U.gridSize) or 80
        local cursor, plan, calls = {}, {}, 0
        for _, group in ipairs(groups) do
            local maxX, maxZ = grid - group.width, grid - group.height
            local point = cursor[group.name] or { x = 0, z = 0 }
            cursor[group.name] = point
            for _ = 1, group.amount do
                local found = false
                while point.z <= maxZ and not found do
                    while point.x <= maxX do
                        calls += 1
                        if calls % 300 == 0 then task.wait() end
                        local okCan, canPlace = pcall(U.canPlace, virtual, plot,
                            group.name, point.x, point.z)
                        if not okCan then return nil, "canPlace failed: " .. tostring(canPlace) end
                        if canPlace then found = true break end
                        point.x += 1
                    end
                    if not found then point.x = 0 point.z += 1 end
                end
                if not found then break end
                placed["virtual_" .. tostring(#plan + 1)] = {
                    x = point.x, z = point.z, nm = group.name,
                }
                plan[#plan + 1] = {
                    id = group.id, name = group.name, x = point.x, z = point.z,
                }
            end
        end

        local capacity
        local values = shared("Values")
        if type(values) == "table" and type(values.MinionCapacity) == "function" then
            local okCap, result = pcall(values.MinionCapacity, nil, data)
            if okCap then capacity = tonumber(result) end
        end
        local placedCount = 0
        for _ in pairs(data.minionVillagePlaced or {}) do placedCount += 1 end
        local free = capacity and math.max(capacity - placedCount, 0) or nil
        return {
            data = data, plan = plan, total = total, capacity = capacity,
            placed = placedCount, free = free,
        }
    end

    local function callMinionService(method, ...)
        local svc, why = service("MinionVillageService")
        if not svc or type(svc[method]) ~= "function" then
            return false, tostring(why or (method .. " unavailable"))
        end
        local args = table.pack(...)
        local ok, result, extra = pcall(function()
            local response = svc[method](svc, table.unpack(args, 1, args.n))
            if type(response) == "table" and type(response.await) == "function" then
                local values = table.pack(response:await())
                if not values[1] then return false, tostring(values[2]) end
                return table.unpack(values, 2, values.n)
            end
            return response
        end)
        if not ok then return false, tostring(result) end
        return result, extra
    end

    local function plantBatch(maximum, automatic)
        if plantBusy then return false end
        plantBusy = true
        local ok, err = pcall(function()
            plantStatus.Text = "Calculating placement..."
            local snapshot, why = getMinionPlan()
            if not snapshot then error(why, 0) end
            if snapshot.total == 0 then
                plantStatus.Text = "No minions in inventory"
                return
            end
            if snapshot.free and snapshot.free <= 0 then
                plantStatus.Text = "Village full (" .. tostring(snapshot.placed) .. "/" .. tostring(snapshot.capacity) .. ")"
                return
            end
            local amount = math.min(#snapshot.plan, snapshot.free or #snapshot.plan, maximum)
            if amount <= 0 then
                plantStatus.Text = "No free placement cells"
                return
            end
            local succeeded, failures = 0, 0
            for i = 1, amount do
                if not player.Parent or (automatic and not autoPlant) then break end
                local entry = snapshot.plan[i]
                local result, extra = callMinionService("placeMinion",
                    entry.id, entry.x, entry.z)
                if result == true then
                    succeeded += 1
                    failures = 0
                    plantStatus.Text = "Planting " .. tostring(succeeded) .. "/" .. tostring(amount)
                else
                    failures += 1
                    plantStatus.Text = "Place failed: " .. short(extra or result)
                    warn("[BrawlEmpire RCU] placeMinion " .. tostring(entry.name)
                        .. " @ " .. tostring(entry.x) .. "," .. tostring(entry.z)
                        .. ": " .. tostring(extra or result))
                    if failures >= 3 then break end
                end
                task.wait(0.6)
            end
            if failures >= 3 then
                plantFailures += 1
                if automatic then autoPlant = false end
                plantStatus.Text = "Stopped after 3 consecutive errors"
            else
                plantFailures = 0
                plantStatus.Text = "Batch complete: " .. tostring(succeeded) .. " planted"
            end
        end)
        plantBusy = false
        if not ok then
            plantStatus.Text = "Error: " .. short(err)
            warn("[BrawlEmpire RCU] Planting failed: " .. tostring(err))
            if automatic then autoPlant = false end
        end
        return ok
    end

    local function previewPlanting()
        plantStatus.Text = "Calculating..."
        local snapshot, why = getMinionPlan()
        if not snapshot then
            plantStatus.Text = "Unavailable: " .. short(why)
            ctx.notify("Plant Minions", short(why), "Error")
            return
        end
        local count = math.min(#snapshot.plan, snapshot.free or #snapshot.plan)
        plantStatus.Text = "Inventory " .. tostring(snapshot.total)
            .. " | fits " .. tostring(count)
            .. " | village " .. tostring(snapshot.placed) .. "/"
            .. tostring(snapshot.capacity or "?")
        ctx.notify("Plant Minions", tostring(count) .. " minions fit the current plot/capacity.", "Success")
    end

    local function toggleAutoPlant()
        autoPlant = not autoPlant
        if not autoPlant then
            plantStatus.Text = "Auto planting OFF"
            ctx.notify("Plant Minions", "Automatic planting stopped.", "Info")
            return
        end
        ctx.notify("Plant Minions", "Automatic planting enabled; batches are limited to 50.", "Success")
        task.spawn(function()
            while autoPlant and player.Parent do
                plantBatch(50, true)
                for _ = 1, 60 do
                    if not autoPlant then break end
                    task.wait(1)
                end
            end
        end)
    end

    local function planarDistance(a, b)
        local x, z = a.X - b.X, a.Z - b.Z
        return math.sqrt(x * x + z * z)
    end

    local function createFarmRoute()
        local p1, p2, p3, p4 = farmCorners[1], farmCorners[2], farmCorners[3], farmCorners[4]
        local length = math.max(planarDistance(p1, p4), planarDistance(p2, p3))
        local rows = math.max(1, math.ceil(length / spacing))
        local route = {}
        for i = 0, rows do
            local t = i / rows
            local a, b = p1:Lerp(p4, t), p2:Lerp(p3, t)
            if i % 2 == 1 then a, b = b, a end
            route[#route + 1] = a
            route[#route + 1] = b
        end
        return route
    end

    local function walkFarmPoint(destination, runId)
        local humanoid, root = currentCharacter()
        if not humanoid then return false, "Character unavailable" end
        if planarDistance(root.Position, destination) > 300 then
            return false, "Next corner/row is over 300 studs away"
        end
        local timeout = planarDistance(root.Position, destination)
            / math.max(humanoid.WalkSpeed, 8) + 4
        local elapsed, stuck, previous = 0, 0, root.Position
        while farmActive and farmGeneration == runId and elapsed < timeout do
            if planarDistance(root.Position, destination) <= 2.5 then return true end
            humanoid:MoveTo(destination)
            task.wait(0.2)
            elapsed += 0.2
            if planarDistance(root.Position, previous) < 0.3 then stuck += 0.2 else stuck = 0 end
            previous = root.Position
            if stuck >= 1 then
                humanoid.Jump = true
                stuck = 0
            end
        end
        if not farmActive or farmGeneration ~= runId then return false, "Stopped" end
        return planarDistance(root.Position, destination) <= 5, "Could not reach route point"
    end

    local function stopFarm()
        farmActive = false
        farmGeneration += 1
        local humanoid, root = currentCharacter()
        if humanoid and root then pcall(function() humanoid:MoveTo(root.Position) end) end
        renderFarmStatus()
        ctx.notify("Farm 4/4", "Route stopped.", "Info")
    end

    local function startFarm()
        if farmActive then return end
        if #farmCorners ~= 4 then
            renderFarmStatus("Cannot start: corners " .. tostring(#farmCorners) .. "/4")
            ctx.notify("Farm 4/4", "Mark all four corners first.", "Warning")
            return
        end
        farmActive = true
        farmGeneration += 1
        local runId = farmGeneration
        renderFarmStatus()
        ctx.notify("Farm 4/4", "Zigzag collection route started.", "Success")
        task.spawn(function()
            while farmActive and farmGeneration == runId and player.Parent do
                local route = createFarmRoute()
                local completed = true
                for index, point in ipairs(route) do
                    if not farmActive or farmGeneration ~= runId then return end
                    renderFarmStatus("RUNNING | pass " .. tostring(index) .. "/" .. tostring(#route))
                    local reached, why = walkFarmPoint(point, runId)
                    if not reached then
                        completed = false
                        if why ~= "Stopped" then
                            farmActive = false
                            renderFarmStatus("Stopped: " .. tostring(why))
                            ctx.notify("Farm 4/4", tostring(why), "Warning")
                        end
                        break
                    end
                end
                if not completed then break end
                task.wait(1)
            end
            renderFarmStatus()
        end)
    end

    loadCorners()
    renderFarmStatus()
    if #farmCorners > 0 then
        farmStatus.Text = "STOPPED | Corners " .. tostring(#farmCorners) .. "/4 restored"
    end

    ui.toggle(left, "Auto Click", "Uses RCU's native ClickController and its unlock checks. EventController also handles nearby meteorites and piñatas on each native click.", clickActive, toggleAutoClick, "activity")
    ui.action(left, "Preview planting plan", "Preview", previewPlanting, {
        icon = "scan", desc = "Calculates minion sizes, available cells and village capacity without placing anything.", width = 76,
    })
    ui.action(left, "Plant one minion (test)", "Plant 1", function()
        task.spawn(function() plantBatch(1, false) end)
    end, { icon = "hand", desc = "Places only one minion using the original placeMinion(itemId, x, z) method.", width = 76 })
    ui.action(left, "Plant a batch", "Plant", function()
        task.spawn(function() plantBatch(50, false) end)
    end, { icon = "hand", desc = "Places up to 50 minions per manual batch, respecting available capacity.", width = 76 })
    ui.action(left, "Toggle automatic planting", "Auto", toggleAutoPlant, {
        icon = "repeat", desc = "Checks the inventory once per minute and plants in batches of up to 50. Starts OFF.", width = 76,
    })
    ui.action(left, "Mark next farm corner", "Mark", function()
        if #farmCorners >= 4 then
            ctx.notify("Farm 4/4", "All four corners are already marked. Clear them to mark again.", "Warning")
            return
        end
        local _, root = currentCharacter()
        if not root then ctx.notify("Farm 4/4", "Character unavailable.", "Error") return end
        farmCorners[#farmCorners + 1] = root.Position
        saveCorners()
        renderFarmStatus("Corners " .. tostring(#farmCorners) .. "/4 saved")
        ctx.notify("Farm 4/4", "Corner " .. tostring(#farmCorners) .. "/4 marked.", "Success")
    end, { icon = "map", desc = "Stand on each plot corner and mark them in clockwise order.", width = 76 })
    ui.action(left, "Farm spacing: " .. tostring(spacing) .. " studs", "Change", function()
        local values = { 3, 4, 6, 8, 10 }
        local nextSpacing = values[1]
        for index, value in ipairs(values) do
            if value == spacing then
                nextSpacing = values[index % #values + 1]
                break
            end
        end
        spacing = nextSpacing
        farmHelp.Text = "Four corners " .. tostring(#farmCorners) .. "/4 | spacing " .. tostring(spacing) .. " studs"
        renderFarmStatus()
    end, { icon = "list", desc = "Changes the zigzag row spacing. Default is 6 studs, as in v13.", width = 76 })
    ui.action(left, "Start Farm 4/4", "Start", startFarm, {
        icon = "play", desc = "Walks the four-corner area in a continuous zigzag. The game collects by character contact; no pickup remote is invoked.", width = 76,
    })
    ui.action(left, "Stop Farm", "Stop", stopFarm, {
        icon = "square", desc = "Cancels the current route and stops character movement.", width = 76,
    })
    ui.action(left, "Clear farm corners", "Clear", function()
        if farmActive then stopFarm() end
        farmCorners = {}
        saveCorners()
        renderFarmStatus("Corners cleared | 0/4")
        ctx.notify("Farm 4/4", "Saved corners cleared.", "Info")
    end, { icon = "hand", desc = "Deletes the saved four-corner route.", width = 76 })

    ui.info(left, "Collection behavior", "Farm 4/4 walks over the marked plot in a zigzag. It relies on the game's touch collection behavior; it does not call pickUpMinion.", "shield")
    ui.info(left, "Planting behavior", "Planting spends minions from inventory. Preview first; use Plant 1 to verify the first placement before a batch.", "shield")
    ui.action(right, "Refresh minion data", "Refresh", function()
        local data, why = readData()
        if not data then
            addStatus(ui, right, "Minion data", short(why), "database")
            ctx.notify("Minions", short(why), "Error")
            return
        end
        local inventoryCount, placedCount = 0, 0
        for _, item in pairs((data.inventory or {}).minion or {}) do
            inventoryCount += tonumber(item.am) or 1
        end
        for _ in pairs(data.minionVillagePlaced or {}) do placedCount += 1 end
        addStatus(ui, right, "Inventory minions", tostring(inventoryCount), "package")
        addStatus(ui, right, "Placed minions", tostring(placedCount), "users")
        addStatus(ui, right, "Farm corners", tostring(#farmCorners) .. "/4", "map")
        addStatus(ui, right, "Auto Click", clickActive and "ON" or "OFF", "activity")
        copyDiagnosticsNow(ctx, right, "Minions & Farm")
        ctx.notify("Minions", "Minion data refreshed.", "Success")
    end, { icon = "refresh_cw", desc = "Read-only refresh of minion inventory and placed count.", width = 76 })
end

-- Lucide icons: official SVG artwork rasterized to white 64x64 PNG for Roblox ImageLabels.
-- Source catalog: https://lucide.dev/icons/ (embedded locally; no runtime fetch).
local RCUIconData = {
    egg = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAABmJLR0QA/wD/AP+gvaeTAAAE/UlEQVR4nO2bXYgWVRjH/8d1y9ws03LXLGlZi7LU7UtZitSkj4vCLgtKiZYkuioCu0giiC4igqIoKoiQCooCg8yyRM0+pCTqorKifG1dtdg2xHW31d1fF/Puxbs9Z+a8786ZEdofLCzP8Mz//zzzzsyZOWekSf7fuDJEgXMlLZDUKglJf0j62Tl3sAw/hQB0AS8A+/FTAZ4HlpXtNzeAG4DdKUX7+BxYVbb/hgFagXcaKHw8bwFzyq6nLqpH/XAOxY9xCLi+7LqCAO4HTuRY/BjHgXVl15cK8GhGESPAFmAt0AFMrf51AHcDHwKjGftYX3adJsD6DONbgcUB++kEtmXs68EiagoGuCvlyA0C64DgMQfggPuquRajwO0xawoGWAoMeYweApZOYN9dwJ8pjb0yz1oaMTgT2OcxeAC4KAeNS6qNtPgVODOPWho197rHWB9waY46i4G/PVob89Kp19Rqj6HjRLhnAzfiv73ekrdelpkW/GP6hyPqPuLR3AecFkvXMvKYx8h2YEpE3SnATo/2hli64020AUcNA8eAjgL0L8S+PR4BzomtL+DpUo+AUn+BT8YWnu05+r9T4DlIcg3q9fwKZtazr3rP13sltRjxx51zg3Xuq2GccwOSnjA2zZDUHUWU5AJkDXp6gFOjiKb7mQYcNPz8QowLMcl92KK0pzNgg8fTyhhirxlCQ8DZuYuFe2oDhg1fr+QtdArQbwi9natQY942Gb76gOaQ/NBzZbkk6+r6ZrDTeLxhxGZJuiYkObQBNxuxQUlbAvNj8r6kISNuef4PoQ1YYcS2OeeOBeZHwzl3VNJOY9OKkPzMBgCnS1pibPokRKAgLC9XEDA4C/kFdEpqMuKfBuQWxS4j1iz7wNUQ0gDrReawpO8CcoviG0knjHguDbjYiO11zg0H5BZCdRj+k7HJ8l5DSAOsR9y9AXlFY3lqz0oKacB5Ruy3gLyiqRix87OSQhpgvWQ4HJBXNL1GLHNSNaQBZxixvwLyiqbfiGW+Mg9pgHUvLezZvw6sQVku4wBrSms0IK9oRoxYZn0hDbBud9MC8opmuhGznhFqCGlAnxFrDcgrGstT5rUqpAE9RmxBQF7RWPOQlvcaQhpgjbCuCsgrGsvTj1lJIQ3YY8SWALMDcguBZBGVNRlrea8hpAE7jFiTpNUBuUVxm+xarPcE9UGyWuOA8d7NegQtBeBLw1+FOlalZAk8YwjASbCiE7jW4+2pPEUWeURKfysE7DB8jQIL8xb62NOE0hYrAWs8nj6IIXadR6wPmJ+7YLafduy5CoCuWKLvegT3ANakaSwfM4BvPV7iTdYA80mmoC22AtZ4PG8PLfgXUvYD82IbWOsRB9hFxFUawBzgixT9O2JpjzfyYoqJ/cDyCJorSRZi+Hg2b800M83A5hQzI8BLQFsOWnOBl0lfRL0JmJpHbfUYmw58lGIKYAB4Drisgf0vIvl8ZiBDYzMTWJ4zoaEiycqQVyWFnHvfK5lM3S3pB0k9zrn+6n5mSZonaaGkZZJuqv6fxUZJ3aXOUZA8KzyEvVAhFv8AD5RWtAVwOcl4IDZfA51l12sCNAHdpH8a1ygV4B7Amqg9uSBZUrMG+GyCRY+SjC3uJHDJS71E/3IUaJd0q6RVkq6WNDcjpVfSV0rm/N9zzllTXrlR+KezwFmSLlAybTU263REyXRbZezOMMkkxfAvWi80u4xdsB0AAAAASUVORK5CYII=",
    book_open = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAABmJLR0QA/wD/AP+gvaeTAAADD0lEQVR4nO2azUtUURjGn6PmopKMoE+xTRiaJrRoEa2CCBJdBC6SIFoWWfQHBBHtW7SNgtqUtTGEICgii6BFKiW2aNcHmmFlZSrVr8Wdket47zh3vDOv5PnBwMw97znPc5577swsXsnj8XhWMC7fIFArqUPSXkkbE649JemDpGFJ/c65d0kmA/WS9kvaJWmbpNUJ9cckvZB0zzn3LdFMoBq4AHwnPV4C3cDaPLo1wFlgIEXdSeA8UFXo5muAxykayGUcOA1UhjQrgTPA5xLqPiRP+FkjDugroYkw/UAdUA88K5NmLzDvsXc5ARyTdLOgo5IOoxkPm8qoedQ5dyv7ITeAIUm7IyaNSnou6XcCoXWSmiTVFWEyzHtJI5K+JphTJWmfooMdcM7tWXAV2B5zbO4DSb+Bw+s2AJeALwmO6gRwEdixBN01wIOY9RfeFOBwTHHRJnLW3wDcKGDz14H1KWnujNE4FFXcGVWZhpEcnXN5Nt+dspaL0enM1lSE6vP+KUoL59xlSa8jhl45566krBV3A+f2WhFTUGpGIq69KbsL2QWwbPABWBuwxgdgbcAaH4C1AWt8ANYGrPEBWBuwxgdgbcAaH4C1AWt8ANYGrPEBWBuwxgdgbcAaH4C1AWt8ANYGrPEBWBuwxgdgbcCacAB/owootL1sGQJUxwz9yb4JBzAeU3wwNUflZ2EnSMBY9k04gAFJsxHF14A2YFWazkoJQaNnh6SrEcMzkgazH+aOt3NuEuiTdCRnwmZJfZmFk/iY1yqroGX1bYEbaJDUrqBVtlnSViVvlY2j1zn3I064BZjN18G0RJ4A7UBPxFgP0AE8LaH+DNC0WPrdJTSQ5VPEtfEy6J4q6IwQhFDKk1BuZoCTiR4UoBm4A0zbel8S08BtoDFun4u2xhF0WLdK2lJIfYhaSY2SDmTmF8OgpEcKusqS9Pwj6aOkIefczyK10wNoBe4muHM9QIu179Qh+JbP1zM8AbRZ+ywpBD+1vyI2P8ViP1H/C8CJiACOW/sqK0AXMJx5dVn78Xg8nhXJP0I0+fTUxFe+AAAAAElFTkSuQmCC",
    trending_up = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAABmJLR0QA/wD/AP+gvaeTAAACHklEQVR4nO2Zv2oUURTGvxsEyxQaNkYs0qQwj2AVwdJOLARfQfAFkt5SCGiSJm/gCyg+hLhJZWNhIQgKkkZ/FrkDcd3d+39mR84PFmbZe8853/nuvczsSIZhGIZhGIZhGIZhGCsGsAG8AS4o5wJ4PrSmJLz4mvwGdrr4a0OKi+RB5XhO0tPuyxga8KlBzG/dxRga8EzSj8oxP3cX1yoHro5z7h2wLemepOuB4euS9iXdaV7YqgFMgA+RB+Hjbt4YtkAQYCLpraTd1Lmjb0CJeKlRA4AnwCmwD6y3yOHzbEp6r8Xij1vlngvggFcz++2jL7R2rk1gumSfH/l6lp4BNQtywOGChOfAVsVcoQPvBFjzY9s3ICC+ahNSxPvxbRvgxb8OiO+YUrAdiFz2M3PaNYA452fJWgkkOt+8AYSd/77kt6SVQIbzTRtA2Plz4HbEmOBKINP5Zg2IFL+VOraF+OoNyBGU24Qa4n2cX3PmPupFfO7cWuJ9rHlx0m6bS8Snxqgp3ue9z98H8osc8ctO+ylwKyHWUSBW1mkfyHsDeAjczRFffJInxlxEkvPFEOdWlPMZsWfJcj6bCJeK7+sjcnT8P85n5Fo5589KnU/I2a/zvpiXfTg/J68DDoCv/nPQq/O+iN0hxA/N1fcC2wvGnEnac8596aGe4QBu8u8jbNEfGKMD2OPyNvQnl29lJ0PXZBiGYRiGYRiGYRiGUZs/L8eqVUTY5XgAAAAASUVORK5CYII=",
    pickaxe = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAABmJLR0QA/wD/AP+gvaeTAAAFV0lEQVR4nO2bXYgVZRjH/+PuRmmpW7brSqiZggZ9kl8gVIRlqUltRRFRV1Hd9HVTERRFZBGEUdQa1IWFGUld9EFYGKKVlCituYkggRuum+56U7tuu/vr4p1jw+l933nn7MzZc9T/5Znn6/ecmee8M/Me6YxOb0V5BgOmSWqT1CJpiqSG+NCopOOSeiX9EUVRX555x6KKGwC0SlouaamkqyQtkDQ10L1f0j5JeyTtlLQ1iqLuSmupqoBpwAZgmHy1F3gJuKKaPJnOAKBF0g5Jc4sp56T2SOqQtCGKor/KarhO0kpJs2Quq+2SPomi6O+Ca5KAj3L+1tN0FHgOmAK0At847LqB6ythCj4DgBmSDkmaUEmiMapf0pCkVo/NkKT2KIo+zxK4MYPtQtnhu2VOw92S9ks6KOmIpL4oioYlCWiS1CxpuqQ5kuZLulJmgM4MyN0cYHOWpM1A5iYECbjHcuqNAKGT3xV3HvAYsB0YzeGyOQGsyYs7WegSR8JvgUXAmNcUwFzgVaAvAHRHDOtqwqo8uJPFNQE9noIOAi8Al+SQaw5wxJNrEzABWAEMeJqQ75kAPOkpqqQR4GtgFZB5YGKm/a+e+J3JuFVtAtAIbAloQkldwANA0LAF2mIflz7DcqnFzfZdDhX9RLqKnARsztAEgAOYIeqcEwHwHSn+viZ0A+fk1oQ44RrMAMyyJN4JLM0bPrAJ9+XagETSVuBRYHdgE0aBd4HmPOEDmvB2IQ0oS74E+BAYCmjEYcx8yA0+riECfrDE2lgUt62IWcBbjm8iVJXCv+eIt7YoXl9BszG3zllXeJXCb/PEXFYUZ0hxi4CfCobf6In5VVFsWYpsAJ7GLJTyhl/vidkDXFgUVyZhpr9LWwuABzgGTC6KKUuxzbiH4i4yLpsD4Ut6tiiuLAUvdxRXxGlfrj+BiUWxhRb9sqO4izLGSYPvdXz+YFFsIUWvxr046gLaAuOkwXdhHrActxzbVTSnq+jVpC+IUpsQCD89tn3NYXNZdaj/KzoEPrUJWeBj+3nYF18vVhP+ZmAwEN7ZBMyTn+9C4RN+31tsf6kF+BPAFx6g/ZhH8KVv3reC/K1ka6nB9vRq1GVfTfhbY7AOD1gXMJMMp72ljvkOv7uLhPdd84PAyoRtWhPSdH9APd0Wv3XjDp9TEw4TP1Tx1PSxxW9bTcCXNcE3E3xan1LXMxafozUDH/v7nuMlZbuLHAEWe2Lf5og1pZ7gB4A3gaccx3/EcS8BXO3wWZAHfOq0D/B3vdAYAtYCNwDnxfYNwM8O+7scOWY47K+tZXinP7AY+wpvP9BgsZ/oyFH5e8Pxgk/4f+DwvddiO8Fh216X8HGMi7HPjU7KZoGnAXfUJXwi1juOOCvK7M522K2uW/g43hzsr+S+LLNrc+QMH4K1Bp+Iu8kSbwSYnbBx/QxeWtfwcexljrjPJ2xud9ikL4RqGT6Ro9MS+0DieGVL4XqAj/M84chxTXw8+80QcCPFLW9z3byEGXK2e4QtmPcQhyzH3vAFbMXszqx5+ETOrY58Lv1vwZQMtq6e4OO8rjs+m/7B7He2BmoC+usJPpH/08AGvO8LstDh9HBK8nGFj2s4F7Nfyad9+J4g4f7NnOTxGXf4RC2NmCfB5Zs5hzGbNC5IC9CepQG1BF9WVyNmr9KdwC2Yf7YEObougYcstjUJPybhHoIDwCPAZGAq8PgpB18S7p/BENU3vHRyIXTstIQvCbP7OmSjY0mDpwx8ScBNuJfESfVg/sV16gloAV7Hfkn0Aq8A5493nWNVyA7sRkmXy/y5CUm/S9obRdFIsaWd0RlVQ/8Ctv58H7n59UQAAAAASUVORK5CYII=",
    calendar_days = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAABmJLR0QA/wD/AP+gvaeTAAAEqklEQVR4nO2bXYhVVRTHfysUoQgkNSpuMBpRzfRQ4ZQWFdnXQ4oV5UsvFkgvYU/11AdUBBo92GM9JEVQDoGhEH2QUJTTB2g5jkGafYxgOZakNiPF/Hs4Z/J6Z+1zz7mz7z334vm9nbXXXnuddc7ZZ52914GKiqhI6pe0StKCiDYXpDb7Y9lsC5I26jR/SVoRweaK1NY0G2P4Gh1JA5rJSAS7I47dgRg+A8wp4MgSYBVwOXCho1JzZP2StrTo2/82HNlrksYaXQQOAyPAu2b2xyzHTa1KNUlvS5pyrkS3ckrSBknnNjs/a3Ly1wHbgYujRLPzfAPcY2a/hxSCAZBUA74GLmqDY53kK+AWMzvlNZ6T0fElev/kAa4Hngo1uneAkglvf6B9D/C9I78UWObIh5r7mMmDjmwY+LVBZsBSoM/R/xuomdmfuUaUtD4wuTye0WeN1yHXgNm+eKwJ6M6VtDnQZ63XJ/QIXOHIvjOzTS2eR0cws3+AR4FDTvM1Xp9QABY6sh+ajD+ZU1aUQnbTye5Lp8mdz0IB8J79qdCgKV8AxxtkHzTpk4dGG8fTsbLwfHXnu6y3QCHMbBxYDewFJoD3gHURTK9LbU2ktlenY0UhdyqcBzPbAVwd2eYR4N6YNuuJdgf0KlUAynagbM76ABSZBJdr9t/2ncJLyV1CAZjvyGr4eXmv4J1T8BFY0kZHyuIyT3jWzwGhAPzYUS86wwFPGJoDjjmyMWBnNHfay3JmLtJ651ToLbDTzNzv8G5D0hDwQB7dag4o24GyqQJQtgNlEzUAkm5Tspc3IWmbpOCyuqSnJR2RNC7pOUmhFepFkramNkcl3RXT55BzW5xV1czvAEkLdeYuriS9H9B9yLH/SEB3a4PeiazApn2GHPvveLox74BlwPkNsjsCV9a7iqEre2fD8XnATQV9CxIzAAcd2U9m5u0NeJlmKPv07EbLVGMuiu4l2U6b5iTwWEB9E7C77ngEeDmgu54zV5tfMbNdrfrZSOxF0SclbSb58hpOFzQ9vWOSBoGbSS7Cp+mmhqf7iaTFwI3AQTObddFFPVEDAGBmo8BoDr1/gR05bR4Fts3SNZcqDyjbgbKpAhDboE7XCS5qojcnzRxvlzS3ie50nWDUXaesAQtngmm/+jrBE5LuDujNl7SrTnePAoWVmlkn2HSLvkgmGDLQSirs1Qm6W+qSnnV0XwzoenWC18YKQMxHYLEj65OfCnurzqGVaM9utFXrmAEYZmZ9wMeBVPjDnDKAjxqOTwKfF/QtSLvqAyZJ6gsfDui+BTwDjANHgeeB1wOmp+sDJoF9wP1mdjiW3y6tzAHdRFlzQE8SCoD33PZSsDxf3ZK90El5z9gNkua17FKHSN86VzpN7pdpKAC7HVkNeFVNsrYu4An8Evt9nnJoIfICklJUr9z8Z5Iq7GZlc53GgAHgKqdtCugzs8by2jCSXnBm0l7ljayohQIwD/gMGMwdte5kDBgM5Q7BmT0tOV1Jcrv3KoeAlVmJU+arLf3T4lZgA+D+cNClTAFvAkvN7NssxcxfZupRMjHeR1IJekmRvh1CwG8k/zJsN7NfSvanoqKiovv5D4XW8n4aX5WAAAAAAElFTkSuQmCC",
    store = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAABmJLR0QA/wD/AP+gvaeTAAAE2UlEQVR4nO2bXYhVVRTH/3s0q5dqZsym6CGjD/pQkylwolEZhuolKCwL6qG0iQIzg8KHgsKejCB7CwoKy6SkhyaJIAozRKlxMvwKMq2Q0jEbsRFrxnt/PZxzx9uZvc/HPV9Tc38vM7Nnr7X/a52z991n7XOlJlMbk9YBcIGkmyRdkl5OIoYkDRpj/ix4XA9gLvAhMEp5jPoa5hYd/CpgrMTAg4wCK4sMfrLyZNJ4Eq0BQKek7ZLOSTpQQYxJ6jLG7IxrEDsBwPmSBiRd34CwItkvqdMYczpTr8CrjtvuV+AOYFqmA4ZrmQbcCfzm0LQu6wF7gIploArQnelgyXR1h+jqyWqQC4GfHZlem8kg6fStdWg7DLRmMcB6xwB7gfMyiCGtvnOB7xwa16d1frfD8d/AvIxiSA1wA3DaoXVpo05nAUcdTldnHENqgNUOrceAjkYcfuxwuI0CV/y4AC3AFofmT4H4ex7gMYejEeDqHONIBTAbOOnQ3leckxIB+hq+eP5t9JXDweZEt1GJ4J6+W0NjAB50GDa2kJQE0OFrtvFAmOEOh9GSAvVnArDEEcs2l8EsoGox2FCw9swA3rPEUwVm2jr3OjJ2YwnaMwGY54hpca1PS13/NpsPSfvyFpojex3t7bVf6hNwytLRSLo4S0UF49I+XiuoT8ABR+eHXN6By4DXgJ/8W2sY+Ai4LcRmOvAEMID3TPEX8A3wODA9xG4h0A+c8OfxIWAdcKnLJkT7D7YBDN4jZJARYKGl/2LguGOOVYEXCXzmAjNx7zMAvgTaAzYtwBrsCzTA7w593cApS/9f6nUFBb4k6XlLxiqSdsmrBw5K6pV0v6SoZ4KvJW2QV8OfI6lP0VNqSNKbknZL6pB3FTsjbM5I2ijpC0nzJd3q/7TpW2OMeaH2RzABbZK+jyHyv8pRSdcZY4ZrDfVrgIwxf0haJu+K/9+oSFpWH7wUSIAkGWM2y0vCWALno5Kek3Qwoaj3JW1KaPOjvGmaRN8ZScuNMZ/EtgAWALtDFqwau4BbfJt24N2QBavGMLACb+E1wEq81T2MKvA2fp0vgb49QFeCZP0rCS0Op0eAd4C7gAl3ETAHeAX4lrMr8THgMz/Yiyw2rcBTfp8jvs0IsBN4GZhwHuHruwfYCAw5tKYr3jicNlZnyxFgqU1olN2EqzfVaCagbAFlM+UT4Hz4yArgZkn3Spqt+KfRyNtTbDLGDOalLZ6SBj8FgBnAWw77uFSBN4DI9xEa/RTI8w54XdLDKX0YSY/6v+dSks9lDcDbGT6SocvlwPwM/Y2T1yKYdRXZyFtHMievKXCFpe2wvHpCHLokXR5ouzKNIBd5JcB2Z203xsTaQgMfSLov0JzLgeyU3wc0E1C2gLJpJqBsAWXTTEDZAjLE9qCVSUVoxNJ2TQy7ornW0nYyyihOAvZY2p6m6C8phID3zuIqy79cp8PjxNkJ9ktaEGhrkzQAbJF0wmJjK0N3+Tu8OCSxb5W0SPZX+PujBoosUOAdVh6QNKGUPckZlnSVf9rlJHIKGGOOS0r8TYxJwIqo4BMBPEv0ic9koAI8k1nggSTcDuwvOcAw9gG9SWJK/OIj3lHYIkk98gqdMxxdW3X2Gf6gvDmZhLj2o5IOSfpc0lZjTDXhOE2aNGkydfkHgIzUbY3fanMAAAAASUVORK5CYII=",
    hand = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAABmJLR0QA/wD/AP+gvaeTAAAFVklEQVR4nO2bbYhUVRjH/2ddzdxaNcu2KIytFcGytDfwiykUlEUgUVRCbxDUKmRU1IaElIX1wa30QxZhREJ9sQyK2LKkD1m01rpUoNTKGmxb6e5miy+lvz7cO+PsnXPuzNw5M3fG9g/7YZ59znP+z//e8zLPOSON4/8Nk0anwARJl0uaFZr6JPUaY46nwadqAKYBLwB/kI9BYC3QnDbPigC4EthvSTyKfcD8tPl6BTAXGCoi+QwOAnPS5u0FQCPQU0LyGXQTzBX1DeDOBMlncHva/IsCcA7wNLATGA3JDwAfhE8yihNAB9AMTAVWh7YovgW2EUyQAH8DXwFPAjPSzluSBNwHjJT4ZN+wxNlcYowhYHkaOeeSfqpE0hncZYl1d8JYj5eTQ0MZyd8kaW3C5v9abP8kjLUOuD5h22QCEMzOnUppJxmBkfQKkCiXxoSdLpbUZrH/KWm9gq3tDZLukV0kG1nXkoekNyV9JuliSasknRXxmSNpOTBT0qWSpkj6XdLXkrYZY0bikikZwPOWsXgUmBvxW+0Yt49ZYj7h8O2I+M0DjpUwRxwKeSR92FYB3rF09InFb7qD1IsW35ccvlMtvl0lCJDBduCMaKykk+BEiy3vNTPGDDnaH7PYjtocHa+vK24cFkvaAowZkolXgTLxY5E237hF0h25hrQEsC2DNpsLZ8b87ztJWyUNOv4/Zt+QlgDl4nyHfYUxZoExZpmCFaPL4rMAuCDzoV4FsBVNho0xGzMfjDGjklY62mdXq3oVwMb7L4ttj6N9VsB6FcA2vvNsxhgc7bMrQb0KsK9IW0HUqwDeMC5A2gRyYBuvrjHsDbUkgG3Gds3i3lANAWz79jybMaZHQY0hg7h13BuqIcCGyOdeSTtsjsaYVZKukLRMUqsxxraTk+zVo0QVJX/fkd14RtIvCgokP0tab4yxfRuUlH0TegrE7JIUrSu6xIpFrADANZJuVXCQeZqkYUnfSGoqtoNwM7I5/POFtyS16uQQeTW0+QHQFhYQXLDV8N/zRsAjHPyzBy55bwCwUNJHkvIqMTmohWKoF4yZBIFZkj5UfPKnFKKrQKfyK67FYnKZXFJBVgCgVcGEZ8N2Sa8rvmx1HXCeR27VBbDSMWE8mOMzAdgUMzn+VEsiAMbB8zab8waL4w+OoF/EiLAbmFSVDAsAaHJwvDnjkzsHnG6JMRA1hOv6Ekm7HP1eJmlROcQ9YqbDnt2K5wrwm8XxWuDcqNEYc0LSVZI2lUWv8pjtsPfnWYCljtelG5huixIOh9dqeAh0WPI5hO0gFZhEcKsjiQj3AluAZ4Gky6h3AJ9acvkyrsEDDgFiRahFAGdjP0R9Lq6RAd4+FUQAHnHksLBQw0bg3XoWAZgI9Fm491PMRYp6FwFod/BeU0qQuhQBaCG4aRrFYaCl1GB1JQLQAHzs4NpZOII9aN2IgP3qDsAByrlYWaQIqa7/wKMx/O730UEhEXqBCz3kUiqvhpgnD/C+z84KiTAALPHWYWE+LbjHPMAeYJrvTguJcBzYSAWHBME63459ts9gELikUgQaCfb+cRgG1vkkAcwg2OH1Feh7EJhXTMzE1V2C67IvS2ovwn23pM8ldSs479svaSS8xuKK36Tg+3ybpKsVXHNbpMKHOXslLTXG7C2CV/kAHgaOFHgi1cJWfI/5IkWYD3yfYuIH8LHUlSlCI7CCk7/uqAYOA53Uyq9HJAmYAjwE7Kpg4v3AGjxUoCt6xAXMlnSjgslrvoJfiibpc1TBDdAdCo7tdoZ1ybJR1TM+YLKkixTM7s2yV6IzOCLpoIIC5q8xV97GMY4y8B9Yb/MNw0jFXAAAAABJRU5ErkJggg==",
    play = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAABmJLR0QA/wD/AP+gvaeTAAADJUlEQVR4nO2bTYhNYRzGn3cyiDFsUGNSoikrG5OU0kg+m7CgZMyOrSIbJDu21tgodshEikYssJCkaZpGTVbjoxSNSYPu/Vnce3XSOXPf93zMeefc89ve9z3///M0c5/zflyppKSkpIUxSSYDyyUdkLRF0kpJPyWNSHpgjBlP3p6nAO3AReAH4VSBu8D6vHtNHWAZ8CxC+P/MAJeBjrz7TgXAAA8txQeZBAaARP9yuQMciyE+yAtgc946YgO8ixD2CbgDvLUwoQJcB1blrccJYG2EoEfAksC4Q8CEhRHfgdNAe566rAH2RQjZEDJ2MXAemLYwYgzYnYcmJ4DDYd03mdMN3KYWi824H2amNwBHXA0IzO0FXlmY8Bu4CnRmrceZJAbU57cBg8BnCyM+AieBtiw1OZHUgMBzVgBXgF8WRrwGtmahx5m0DAg8rwe7l6oqcBNYnaaeOA2nakDguf3YxeY0cAlYlIaeOI1mYkD92QuBU8CUhRHvgf1p1HVtMjMDAjW6qP2528TmE2BjmvWbNZe5AYFa/sXmXBpQr+dXbM61AYG6fsRmXgYE6ucbm3kbEOjjIParzcE0C3thQL0Xl9Xm2bSKemNAoKdu4Bazx2YV2JVGMe8MaABsA97MYsIYSRPCZwOkf7F5AvgaYUJf2Dx/lpsJMcZUjTHXJPVJ+hMyZEfYvMIY0MAYMyLpechH68LGF84AVwpnALBJ0vaQjz6EjS+MAY0vQUlPJYVttQ8nLeBtCljE4GghYxBYQ/MXoQqwM41i3hhA7VX4HHavwmfSKuqFAdgvhr4BA2kWLpfDeRhAq26I0MpbYrTqpiitui2O28HIOEU6GKFVj8bIO9ZiNFwejycxAN9izZUkBuBjrLlCvEtSNqu1BkN4fklqb0TjPSFjXVZrY8CePDQ5QfRFycfA0sA4l6Or+XNRUpKIvgr7BbgHjFgIrwA3yDvW4gActRA4Gy+Z55elDbUvK1cmgePM9+vykgR0AMOWwmeovfQU4wcTDYAFwAWiFy8Vatfn/Y21Okl/NNUpqV9Sr6QuSVOSRiUNGWMmkrdXUlJSUpIpfwGSBuBD6zgAmQAAAABJRU5ErkJggg==",
    scan = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAABmJLR0QA/wD/AP+gvaeTAAACZElEQVR4nO2bz04UQRDGvzKBAzEeMJzAcCGsCWo8EK5wgIvGJ+FANvoGPIAvYHwC0EQMZ30BCQsG8M/JeBCIB2I8aLKfhxmShVRtenp7tgep3226a7u+rp2p6empARzHca4xEmpIsgXgCYB7AMYMsyMAz0XkZwJtmoZxAG0ALcPkN4AOgC0R+ZzK6TTJNyS7DGOX5EgS5xd1jJLsBGroknxFcmpQpwskTwOd9rKcaN69WlYidByTnO837o0+DqcBbAO4nXoyQ2QCwHbUmcDitI+hCZfAZTatcdUkyCLhHRj9OwC+GOPlToItAA+0nwJoBSdGks+MSK5GKR8iJNuG9naVQV4qA3yoUXdSysvwMi80WysJ3lTavqaTWDuflLZbmqF5F1BgnJYsBGutEoD/Eg9AbgG58QAY7UeBbU1lMP0kx3lx2dkpV2FXglJ/71pg19Jv7geQHAWwWB6+F5E/dYitCxbPI0vl4TsR+ZtRjuM4juM4juM4juM4juM4DaHfpuiV3lQcaFO3yrZyExl4W5/kuvJ+fb1GzUmpot96M6SVoFhlKU0kWL+/G8wtIDcegNwCclMlAMGF1Q0gWKsVgF9K20yclixoGf9MM7QC8FFpe0hyLVrSkCD5FMB9pWtfs7dKZWcBHBr9e2WfRu5S2bvQJ08AsyJilfiqzl4rq6kQOuU6PCkkR6hXgIawEePwDot6+xhWagjAcqSWHyQnrXHNu4CIfAPwCMBp6skMkRMAj0Xke/QI5ZmwyfBPZppwCXRJbvT758+p8tHUDIqPpuZgFB4jfxI8Q5Ht31ZKeI7jONeVf3rkEXlMbit6AAAAAElFTkSuQmCC",
    coins = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAABmJLR0QA/wD/AP+gvaeTAAAGU0lEQVR4nO2ba4hVVRTH13bG1NHSmVGzQrGxF4VlD3uZjzGpkNSCqZCoD1JBEpREZARFPhJ7WKJmJfRBIlJJM6lP4iNxwF6KiWBqjT1UEjV0HHXG5teHfR1ud9beZ597zj3XyD9cuHffvdb6r3XPfq21r8h5/L9hyk3AB+AiEblKRGpEpLeItIjIcRHZY4zZX05uJQFQAdwDfAD8hB+HgZXAE0CfcnNPBKAnMA34NcJpF07mglZXbl9iA3gggeOFOA3MArqX269IAD2AJSk5XogtwKXl9tEJoBrYVCLnz+IP4NZy+9oJQG9gawT5k8AKYAowDKjOyVYBdcAkYD6wP0LPCWB4uX3uAFAJrI8gPBOoDdRXAUwG9nh0/s65MhyA1z1EG4HLi9TbHXjPo3sL5Z4YgZuBMw6CnwBdU7DxNNDmsDE9DT+SkGt0EPsMqEjRzlSHnb8IHFqpAxjnILUT6OmQGYZ9rJfnXsuAVwnY9QGLHfbmpe9dAIAvFDLtwJ2O/sOwK4GGrUBlhL2e6CtEC9C7NF66yfQDWhUyKz0yvgkNoD7A7lMO2Sn5/bqk4WQExomINsHNT6CzX0Cfj0TkoNI+Pv9DFgEYrbTtF5GvPTIfisipJEaNMWdEZIXy1Zj8D1kE4Dqlbb0xBpeAMWabiNwhIosT2l6ntNUCA85+yCIAQ5S2HVFCxphtxpipCW277HRwyiIA2qx7IAO7PjsdnLIIQDelrTUDuyIipx3tHdviLAJwQmnrlYFdEZELHe3NZ99kEYBDStvgDOz67HRwShSA3CZnIjDU02230nZLErsxoOUCkDxOsQMAGGA88JXYSWa1iGwHFjpEvlfaRgKuxzNN3Ke07TLGNCvt0QBux56tXeiUggLGhmxJPTb/VmQbAuT6A6cU2UXFON4VeNNBJh+THbJ/Kn13EnAMBnYostrmqlBuroPj2LjO1wAbIxwHG+2BDh3vOGSeC7A/FjiWJ/NGgMyV6KfJJiB82AN9ge0BzjcBEz16BmJz9oVoBUYF8KgFJgDXBvTt5eH8TBznq4BvPE63YxMVI4DIGiOwyKHnIEXmAhUblcAqh52fiZMXBJZ6nN8B3BaTXDVwwBOEEbE9/rf+GmCth/P9cZQ1eBQtB6qKJHkX+lAAO4e8SBHZW2A0sNvDeW4cZVXAbw5FHxNnEtH1T/EQBdgHPEnEPgHogp0g12CHowtrfJw7jV3gBRHRZtrNIlJvjGmL7XVnG7NE5OWIbidzNr8TkX0ickTsGWKAiAwVkXoRuThCx7ciMs4YcyyUWCW2klKIZmCwQ8YADwILsSVuNcuryD2KO/GZBj4l7lDFbnE1zHD0Hw5sLujbSETWNk9+BLaImSbagJcIWJk0Qlq5ugWoUfpOx70zDF5vsev2K8DxFJzfANwQ2/E8MlqRcZnSrw7/xHMYJWgRtvsDb2GXxDg4jV37xxTteI5AtcNAp0MLcG8AsQVF8qgE6oEZwJfY5e0INuDHsQWPDdjawcNxA+0zPNzhSKezPnZrGvXIthFwaCk38tdH15LSVNhgjDksIg153+1R5CpF5N0E3LIF8JDyK7YHyFXmXtqxFWBSFvwTA3tbS8MFgfKuxMdeQMsMnxPIHwJHHX0uCVFkjFknNj1WiDoRiTz3i3Qcmx+hHJebgEGOX3BCDB1XoKehjpFXjnLITiyQjZ+6SgLslvaIQj7WRIY7FfWaR6YL9hBUiOuTe+ZHxxDIFSs3KX0aCNza5jBb9LL0II/MKMf3aoqtZMB9qaBTsjNCz+OKDmcmF1it9G8F+ib3KgawWZUWhcxuYiYqgOeBX3KvaZ5+I9G31dqEWnrgvr/7dgls9QJ2Oezdnba9UFJ16GmrduCxFO1UAJ87nN+Ylp1iyc1xEGtLIwhAN2zCwmXjpjT8SEKwO/Cjg2A7MI8ir55iixa+8trMtP0pCsA1wFEP0b3YtFbQFVfseX8O/jTYWuItuaUFNt18wkMY7Pl8AfYsMQTokZOtBm7E/qdnJfoOMR8/kPUlxhDkguB7EtJAI2klNkoB4Grcc0JSLKHcV9lDgJ0YZxP9KIeiiTjlqnMFwGDgfaLnBp/jz/Jf+NV9APpgy1yrgEMeh9uxu73F2D9FpvbfgDSQ2l9ngcvE3sqqFXs3sFnsqXBvcGnqPM4jc/wDK137LlExpRUAAAAASUVORK5CYII=",
}

local definition = {
    Id = "rebirth-champions-ultimate",
    Name = "Rebirth Champions: Ultimate",
    Version = "0.2.24-test",
    Api = 1,
    Tier = "premium",
    PlaceIds = { PLACE_ID },
    Icon = "egg",
    Defaults = { },
    IconData = RCUIconData,
    Icons = { "activity", "book_open", "calendar_days", "castle", "coins", "copy", "database", "egg", "hand", "list", "map", "navigation", "package", "paw-print", "pickaxe", "play", "refresh_cw", "repeat", "scan", "shield", "sprout", "square", "store", "tree-pine", "trending_up" },
    Tabs = {
        { Name = "RCU Eggs", Icon = "egg", Build = buildEggs },
        { Name = "RCU Index", Icon = "book_open", Build = buildIndex },
        { Name = "RCU Progression", Icon = "trending_up", Build = buildProgression },
        { Name = "RCU Mining", Icon = "pickaxe", Build = buildMining },
        { Name = "RCU Dungeons", Icon = "castle", Build = buildDungeon },
        { Name = "RCU Events", Icon = "calendar_days", Build = buildEvents },
        { Name = "RCU Market", Icon = "store", Build = buildMarket },
        { Name = "RCU Minions", Icon = "hand", Build = buildMinions },
    },
}
local ok, result = Core.Modules.register(definition)
if not ok then
    warn("[BrawlEmpire RCU] Registration failed: " .. tostring(result))
    return false
end
if Core.Modules.booted then Core.Modules.load(definition.Id) end
return true
