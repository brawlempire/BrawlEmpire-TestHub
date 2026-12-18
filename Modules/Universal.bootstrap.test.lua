-- BRAWL EMPIRE | Universal bootstrap integration test
-- Run this file with loadstring in a FRESH session instead of the normal testhub.lua loader.
-- It downloads a pinned testhub.lua, applies only the universal-bootstrap replacement in memory,
-- compiles the complete hub, and executes it. The repository's testhub.lua remains untouched.

local HUB_URL = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/d62fc3e6c7cab766bb69a7614dbbaa1ca5b68dbc/testhub.lua"

local env = (getgenv and getgenv()) or _G
if type(env.BrawlEmpire) == "table" then
    error("[Brawl Empire TEST] An existing hub is already running. Close it and run this in a fresh session.")
end

local OLD = [===[
-- RCU MODULE (TEST): wait for registration before booting modules; otherwise a fast key restore can race the HTTP download.
local rcuModuleReady = game.PlaceId ~= 74260430392611
local function bootModulesWhenReady()
	while not rcuModuleReady and not Core.closed do task.wait() end
	if not Core.closed then Core.Modules.boot() end
end
if game.PlaceId == 74260430392611 then
	task.spawn(function()
		local url = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/b01aa20eb8c6b226a36ce0f6208ca2e282ac3e26/Modules/RCU.loader.lua"
		local ok, err = pcall(function()
			local source = game:HttpGet(url)
			local chunk, compileError = loadstring(source)
			assert(chunk, compileError or "module compilation failed")
			local loaded, reason = chunk()
			assert(loaded ~= false, reason or "module registration failed")
		end)
		if not ok then
			warn("[Brawl Empire] RCU module could not load: " .. tostring(err))
			notify("RCU Module", "Could not load module. Check connection and TEST branch.", "Error", 8)
		end
		rcuModuleReady = true
	end)
end
]===]

local NEW = [===[
-- UNIVERSAL MODULE LOADER (TEST): register compatible modules before Core.Modules.boot().
local modulesReady = false
local function bootModulesWhenReady()
	while not modulesReady and not Core.closed do task.wait() end
	if not Core.closed then Core.Modules.boot() end
end
task.spawn(function()
	local url = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/290bebcba032641a443e7b7ac4735034981586e6/Modules/Universal.loader.lua"
	local ok, err = pcall(function()
		local source = game:HttpGet(url)
		assert(type(source) == "string" and #source > 100, "universal loader download failed")
		local chunk, compileError = loadstring(source)
		assert(chunk, compileError or "universal loader compilation failed")
		local loaded, summary = chunk()
		assert(loaded ~= false, "universal loader returned false")
		assert(type(summary) == "table", "universal loader returned no status summary")
		assert((tonumber(summary.failed) or 0) == 0, "one or more compatible modules failed to register")
	end)
	if not ok then
		warn("[Brawl Empire] Universal module loader failed: " .. tostring(err))
		notify("Modules", "Some game modules could not be loaded. Check connection.", "Warning", 8)
	end
	modulesReady = true
end)
]===]

local source = game:HttpGet(HUB_URL)
assert(type(source) == "string" and #source > 100000, "[Brawl Empire TEST] Hub download failed or was incomplete.")

local first, last = string.find(source, OLD, 1, true)
assert(first, "[Brawl Empire TEST] Original RCU bootstrap anchor was not found; no changes were applied.")
assert(not string.find(source, OLD, last + 1, true), "[Brawl Empire TEST] Original bootstrap anchor is duplicated; refusing ambiguous patch.")

source = string.sub(source, 1, first - 1) .. NEW .. string.sub(source, last + 1)

local chunk, compileError = loadstring(source)
assert(type(chunk) == "function", "[Brawl Empire TEST] Patched hub syntax error: " .. tostring(compileError))

warn("[Brawl Empire TEST] Universal bootstrap patch applied in memory; starting full test hub.")
return chunk()
