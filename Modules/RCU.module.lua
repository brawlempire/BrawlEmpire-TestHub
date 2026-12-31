-- BRAWL EMPIRE | Rebirth Champions: Ultimate module
-- API 1 | PlaceId restricted | English-first | native, user-controlled automations
-- CI compiles this source module separately from the generated native Hub.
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

local function formatCurrencyName(value)
    local name = tostring(value or "coins")
    name = name:gsub("(%l)(%u)", "%1 %2"):gsub("_", " ")
    return (name:gsub("(%a)([%w']*)", function(first, rest)
        return first:upper() .. rest
    end))
end

local function eggOptionsWithCosts(definitions)
    local entries = {}
    if type(definitions) ~= "table" then return {}, {} end
    for name, definition in pairs(definitions) do
        local cost = type(definition) == "table" and tonumber(definition.cost) or nil
        local currency = type(definition) == "table" and definition.currency or "coins"
        entries[#entries + 1] = { name = tostring(name), cost = cost, currency = currency }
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
        local label = entry.name .. "  —  " .. costText .. " " .. formatCurrencyName(entry.currency)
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
end
local function addStatus(ui, parent, title, value, iconName)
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
        local mapLabel = definition.requiredMap and tostring(definition.requiredMap) or "Unknown"
        if name == "2027" then
            mapLabel = "New Year"
        elseif tonumber(definition.requiredMap) then
            local mapController = controller("MapController")
            if mapController then
                local okMap, info = pcall(function()
                    return MapNav.info(mapController, tonumber(definition.requiredMap))
                end)
                if okMap and info and info.name then mapLabel = info.name end
            end
        end
        selectedMap.Text = mapLabel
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
            addStatus(ui, right, "EggController", "Loaded", "egg")
            addStatus(ui, right, "Auto Hatch", active and "Active" or "Inactive", "activity")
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
    local initialAuto = false
    if currentController then
        local stateOk, active = pcall(function() return currentController:isAutoHatching() end)
        if stateOk then initialAuto = active == true end
    end
    ui.toggle(left, "Auto Hatch", "Uses RCU's native Auto button for the selected egg. This can spend egg currency while enabled.", initialAuto, function(enabled)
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
                if before == enabled then
                    hatchState.Text = enabled and "Active" or "Inactive"
                    return
                end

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
    end)

    ui.info(left, "Automation safety", "Travel uses the game's map navigation and pathfinding. Auto Hatch uses the native egg button and may spend the selected egg's currency while enabled.", "shield")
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
    local left, right = makeTab(ctx, page, "Index Progress", "book_open")
    local data, why = readData()
    if not data then
        ui.info(left, "Index status", "Unavailable: " .. short(why), "book_open")
        return
    end
    local definitions = eggList()
    local coverage, missing = eggIndexCompletionSummary(data, definitions)
    ui.info(left, "Collection tracking", "Live progress from the game's player data.", "book_open")
    addStatus(ui, right, "Egg catalog coverage", coverage, "book_open")
    addStatus(ui, right, "Missing catalog pets", missing, "list")

    local autoClaim = false
    local claimState = ui.info(left, "Auto Claim Index Rewards", "OFF", "gift")
    ui.toggle(left, "Auto Claim Index Rewards", "Claims every Index reward you have already unlocked. Turn ON only if you want eligible rewards claimed automatically.", false, function(enabled)
        autoClaim = enabled == true
        claimState.Text = autoClaim and "ON · checking eligible rewards" or "OFF"
        if not autoClaim then return end
        task.spawn(function()
            local S, serviceWhy = service("IndexService")
            local P, controllerWhy = controller("PetController")
            local F, functionsWhy = shared("Functions")
            local rewards, rewardsWhy = shared("List.IndexRewards")
            local indexUtils = type(F) == "table" and F.indexUtils or nil
            if not S or not P or type(indexUtils) ~= "table" or type(indexUtils.countIndex) ~= "function" or type(rewards) ~= "table" then
                autoClaim = false
                claimState.Text = "Unavailable"
                ctx.notify("Auto Claim Index", short(serviceWhy or controllerWhy or functionsWhy or rewardsWhy or "Native Index dependencies unavailable"), "Error")
                return
            end
            local claimedCount = 0
            while autoClaim do
                local current = readData()
                if type(current) ~= "table" or type(current.claimedIndexRewards) ~= "table" then
                    claimState.Text = "Waiting for player data"
                    task.wait(2)
                    continue
                end
                local okCount, owned = pcall(function()
                    return indexUtils.countIndex(current, P:getExistTable())
                end)
                if not okCount or type(owned) ~= "number" then
                    autoClaim = false
                    claimState.Text = "Stopped · Index data error"
                    ctx.notify("Auto Claim Index", "Could not verify owned pets safely; automation stopped.", "Error")
                    break
                end
                local didClaim = false
                for rewardId, reward in ipairs(rewards) do
                    if not autoClaim then break end
                    local already = table.find(current.claimedIndexRewards, rewardId) ~= nil
                    if not already and type(reward) == "table" and tonumber(reward.required) and owned >= reward.required then
                        local okClaim, result = pcall(function()
                            return S:claimIndexReward(rewardId)
                        end)
                        if okClaim and result == "success" then
                            claimedCount += 1
                            didClaim = true
                            claimState.Text = "ON · claimed " .. tostring(claimedCount)
                            task.wait(1.25)
                            current = readData() or current
                        else
                            task.wait(1.5)
                        end
                    end
                end
                if not didClaim then
                    claimState.Text = "ON · " .. tostring(claimedCount) .. " claimed"
                    task.wait(3)
                end
            end
            if not autoClaim then claimState.Text = "OFF" end
        end)
    end, "gift")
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
    local left, right = makeTab(ctx, page, "Progression", "trending_up")
    local data, why = readData()
    if not data then
        ui.info(left, "Progression status", "Unavailable: " .. short(why), "trending_up")
        return
    end
    addStatus(ui, right, "Rebirths", valueSummary(data.rebirths), "trending_up")
    addStatus(ui, right, "Angel Quest tier", valueSummary(data.angelQuestTier), "activity")
    addStatus(ui, right, "Miner Quest tier", valueSummary(data.minerQuestTier), "pickaxe")
    addStatus(ui, right, "Quest Machine XP", valueSummary(data.questMachineXp), "activity")

    local rebirths, rebirthError = shared("List.Rebirths")
    local variables, variablesError = shared("Variables")
    local selectedTarget = type(rebirths) == "table" and tonumber(rebirths[1]) or nil
    local targetOptions, targetLookup = {}, {}
    if type(rebirths) == "table" then
        for _, amount in ipairs(rebirths) do
            local n = tonumber(amount)
            if n then
                local label = tostring(n) .. (n == 1 and " Rebirth" or " Rebirths")
                targetOptions[#targetOptions + 1] = label
                targetLookup[label] = n
            end
        end
    end
    if #targetOptions > 0 then
        ui.dropdown(left, "Auto Rebirth target", targetOptions, function(choice)
            selectedTarget = targetLookup[choice] or selectedTarget
        end)
    end
    local autoRebirth = false
    local rebirthState = ui.info(left, "Auto Rebirth", "OFF", "repeat")
    if type(data.passes) == "table" and data.passes.autoRebirth == true then
        ui.toggle(left, "Auto Rebirth", "Uses the game's native RebirthService and selected batch size. It spends clicks and requires the Auto Rebirth Game Pass.", false, function(enabled)
            autoRebirth = enabled == true
            if not autoRebirth then
                rebirthState.Text = "OFF"
                local S = service("RebirthService")
                if S then pcall(function() S.setIsAutoRebirthing:Fire(false) end) end
                return
            end
            if not selectedTarget or type(variables) ~= "table" or type(variables.rebirthPrice) ~= "number" or type(variables.rebirthPriceMultiplier) ~= "number" then
                autoRebirth = false
                rebirthState.Text = "Unavailable"
                ctx.notify("Auto Rebirth", short(rebirthError or variablesError or "Rebirth settings unavailable"), "Error")
                return
            end
            task.spawn(function()
                local S, serviceWhy = service("RebirthService")
                if not S then
                    autoRebirth = false
                    rebirthState.Text = "Unavailable"
                    ctx.notify("Auto Rebirth", short(serviceWhy), "Error")
                    return
                end
                local okStart, startError = pcall(function()
                    S.setIsAutoRebirthing:Fire(true, selectedTarget)
                end)
                if not okStart then
                    autoRebirth = false
                    rebirthState.Text = "Unavailable"
                    ctx.notify("Auto Rebirth", short(startError), "Error")
                    return
                end
                local failures = 0
                while autoRebirth do
                    local current = readData()
                    if type(current) ~= "table" or type(current.passes) ~= "table" or current.passes.autoRebirth ~= true then
                        autoRebirth = false
                        rebirthState.Text = "Stopped · pass/data unavailable"
                        break
                    end
                    local amount = selectedTarget
                    local price = (variables.rebirthPrice + (tonumber(current.rebirths) or 0) * variables.rebirthPriceMultiplier) * amount
                        + variables.rebirthPriceMultiplier * (amount * (amount - 1) / 2)
                    if (tonumber(current.clicks) or 0) >= price then
                        local okRebirth, result = pcall(function()
                            return S:rebirth(amount)
                        end)
                        if okRebirth and result == "success" then
                            failures = 0
                            rebirthState.Text = "ON · target " .. tostring(amount)
                        else
                            failures += 1
                            if failures >= 4 then
                                autoRebirth = false
                                rebirthState.Text = "Stopped · native call failed"
                                ctx.notify("Auto Rebirth", "Native rebirth failed repeatedly; automation stopped.", "Error")
                                break
                            end
                        end
                    else
                        rebirthState.Text = "ON · waiting for clicks"
                    end
                    task.wait(1)
                end
                pcall(function() S.setIsAutoRebirthing:Fire(false) end)
                if not autoRebirth then rebirthState.Text = "OFF" end
            end)
        end, "repeat")
    else
        rebirthState.Text = "Locked · Auto Rebirth Game Pass required"
    end

    local function addQuestAutomation(label, tierKey, progressKey, listPath, requiredMap, serviceMethod, iconName)
        local enabled = false
        local state = ui.info(left, label, "OFF", iconName)
        ui.toggle(left, label, "Claims the current quest only after the game's native progress requirement is met. Rewards are claimed while this switch is ON.", false, function(value)
            enabled = value == true
            state.Text = enabled and "ON · waiting for completion" or "OFF"
            if not enabled then return end
            task.spawn(function()
                local S, serviceWhy = service("QuestService")
                local quests, listWhy = shared(listPath)
                if not S or type(quests) ~= "table" or type(S[serviceMethod]) ~= "function" then
                    enabled = false
                    state.Text = "Unavailable"
                    ctx.notify(label, short(serviceWhy or listWhy or "Native quest callback unavailable"), "Error")
                    return
                end
                local lastClaimedTier = nil
                local failures = 0
                while enabled do
                    local current = readData()
                    local tier = type(current) == "table" and tonumber(current[tierKey]) or nil
                    local progress = type(current) == "table" and tonumber(current[progressKey]) or nil
                    local definition = tier and quests[tier] or nil
                    local hasMap = type(current) == "table" and type(current.maps) == "table"
                        and table.find(current.maps, requiredMap) ~= nil
                    local required = type(definition) == "table" and type(definition.quest) == "table"
                        and tonumber(definition.quest.amount) or nil
                    if tier and tier ~= lastClaimedTier and hasMap and required and progress and progress >= required then
                        local okClaim, result = pcall(function()
                            return S[serviceMethod](S)
                        end)
                        if okClaim and result == "success" then
                            lastClaimedTier = tier
                            failures = 0
                            state.Text = "ON · claimed tier " .. tostring(tier)
                            task.wait(2)
                        else
                            failures += 1
                            state.Text = "ON · claim retry pending"
                            if failures >= 5 then
                                enabled = false
                                state.Text = "Stopped · repeated native errors"
                                ctx.notify(label, "The native claim failed repeatedly; automation stopped.", "Error")
                                break
                            end
                            task.wait(3)
                        end
                    else
                        if tier and lastClaimedTier and tier ~= lastClaimedTier then
                            state.Text = "ON · waiting for completion"
                        elseif not hasMap then
                            state.Text = "Locked · required map not unlocked"
                        else
                            state.Text = "ON · waiting for completion"
                        end
                        task.wait(2)
                    end
                end
                if not enabled then state.Text = "OFF" end
            end)
        end, iconName)
    end
    addQuestAutomation("Auto Claim Angel Quests", "angelQuestTier", "angelQuestProgress", "List.AngelQuests", 10, "claimAngelQuest", "gift")
    addQuestAutomation("Auto Claim Miner Quests", "minerQuestTier", "minerQuestProgress", "List.Mine.MinerQuests", 21, "claimMinerQuest", "pickaxe")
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
end
local function buildDungeon(ctx, page)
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
end
local function buildEvents(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Events", "calendar_days")
    local eventController, why = controller("EventController")
    local meteorStatus = ui.info(left, "Meteorites", "Checking...", "activity")
    local pinataStatus = ui.info(left, "Piñatas", "Checking...", "activity")
    addStatus(ui, right, "EventController", eventController and "Loaded" or short(why), "calendar_days")
    ui.info(left, "Native event automation", "RCU's EventController listens to ClickController.onClick and handles nearby meteorites and piñatas. Enable Auto Click in Minions to trigger it.", "shield")
    local lastRefresh = 0
    local RunService = game:GetService("RunService")
    ctx.connect(RunService.Heartbeat, function()
        if os.clock() - lastRefresh < 2 then return end
        lastRefresh = os.clock()
        local meteors, pinatas = 0, 0
        for _, object in ipairs(CollectionService:GetTagged("Meteor")) do
            if object:IsDescendantOf(workspace) then meteors += 1 end
        end
        for _, object in ipairs(CollectionService:GetTagged("PinataEventModel")) do
            if object:IsDescendantOf(workspace) then pinatas += 1 end
        end
        meteorStatus.Text = tostring(meteors) .. " active in world"
        pinataStatus.Text = tostring(pinatas) .. " active in world"
    end)
end



local function buildMarket(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Market & Inventory", "store")
    local data, why = readData()
    if not data then
        ui.info(left, "Inventory status", "Unavailable: " .. short(why), "package")
        return
    end
    local function countEntries(value)
        local count = 0
        if type(value) == "table" then
            for _ in pairs(value) do count += 1 end
        end
        return count
    end
    local inventory = data.inventory or {}
    addStatus(ui, right, "Minion inventory entries", tostring(countEntries(inventory.minion)), "package")
    addStatus(ui, right, "Placed minions", tostring(countEntries(data.minionVillagePlaced)), "users")
    addStatus(ui, right, "Market", "No automatic selling is enabled.", "store")
    ui.info(left, "Sale protection", "Selling and picking up minions are intentionally not automated. This protects inventory and placed minions from accidental changes.", "shield")
    ui.info(left, "Market access", "Use the game's native market UI for individual listings until a complete safe transaction flow is approved and tested.", "store")
end




-- Restored from RCU Minions v13 (rebirthchampions.lua).
-- Auto Click uses ClickController; planting uses the observed MinionVillageService;
-- farm collection walks the marked 4-corner plot in a zigzag. No pickup remote is called.
local function buildMinions(ctx, page)
    local ui = ctx.ui
    local left, right = makeTab(ctx, page, "Minions & Click", "hand")
    local clickController, clickWhy = controller("ClickController")
    local initial = false
    if clickController and type(clickController.getAutoClicker) == "function" then
        local ok, value = pcall(function() return clickController:getAutoClicker() end)
        if ok then initial = value == true end
    end
    local clickStatus = ui.info(left, "Auto Click", initial and "ON" or "OFF", "activity")
    local function setAutoClick(enabled)
        local C, why = clickController, clickWhy
        if not C then C, why = controller("ClickController") end
        if not C then
            clickStatus.Text = "Unavailable: " .. short(why)
            ctx.notify("Auto Click", short(why), "Error")
            return false
        end
        local allowedOk, allowed = pcall(function() return C:canAutoClick() end)
        if not allowedOk or not allowed then
            clickStatus.Text = "Locked · Auto Clicker required"
            ctx.notify("Auto Click", "Unlock the game's Auto Clicker upgrade or pass first.", "Warning")
            return false
        end
        local currentOk, current = pcall(function() return C:getAutoClicker() end)
        if not currentOk then
            clickStatus.Text = "State unavailable"
            return false
        end
        if current ~= enabled then
            local changed, changeError = pcall(function() C:setAutoClicker(enabled, false) end)
            if not changed then
                clickStatus.Text = "Error: " .. short(changeError)
                ctx.notify("Auto Click", short(changeError), "Error")
                return false
            end
        end
        local verifiedOk, verified = pcall(function() return C:getAutoClicker() end)
        if not verifiedOk or verified ~= enabled then
            clickStatus.Text = "Native state not confirmed"
            return false
        end
        clickStatus.Text = enabled and "ON · native ClickController" or "OFF"
        return true
    end
    ui.toggle(left, "Auto Click", "Uses RCU's native ClickController, including its upgrade/pass checks.", initial, setAutoClick, "activity")
    addStatus(ui, right, "Event integration", "Native clicks also trigger meteorite and piñata handlers when nearby.", "calendar_days")
    addStatus(ui, right, "Minion inventory", tostring((function()
        local count = 0
        for _ in pairs((data and data.inventory and data.inventory.minion) or {}) do count += 1 end
        return count
    end)()), "package")
    addStatus(ui, right, "Placed minions", tostring((function()
        local count = 0
        for _ in pairs((data and data.minionVillagePlaced) or {}) do count += 1 end
        return count
    end)()), "users")
    ui.info(left, "Minion protection", "Planting, pickup and sale automation are withheld so the Hub cannot spend or move your minions without your explicit approval.", "shield")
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
