-- BRAWL EMPIRE | Hub V2 test entry (branch test/rcu-module-sync only).
-- Loads the pinned testhub.lua, applies small anchored edits in memory and installs the V2 UI modules.
-- testhub.lua is not modified. If anything does not match, the current hub is loaded unchanged (with a warning).
local REPO = "https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/"
local HUB_COMMIT = "c100df51d74668db9c612c4b731b62eb90e887e3"
local UI_COMMIT = "74aee9c2a4ee939bd2f34aea7d6955562758f4e7"
local SELF_URL = REPO .. "test/rcu-module-sync/HubV2.lua"

local function fetch(url)
	local source = game:HttpGet(url)
	assert(type(source) == "string" and #source > 1000, "download failed: " .. url)
	return (source:gsub("\r\n", "\n"))
end
local function compile(source)
	local chunk, problem = loadstring(source)
	assert(chunk, problem or "compilation failed")
	return chunk
end

-- { anchor, text to insert, head }: the text goes right after "head", the leading part of the anchor ("" = before it)
local EDITS = {
	{ "\tround(knob, 8)\n\tsw.Activated:Connect(function()", [==[	sw:SetAttribute("BEKey", name)
	sw:SetAttribute("BEOn", on)
	sw:SetAttribute("BEReset", 0)
	local function paintSwitch()
		sw.BackgroundColor3 = on and C.Accent or C.Border
		knob.Position = UDim2.fromOffset(on and 21 or 3, 3)
	end
	sw:GetAttributeChangedSignal("BEOn"):Connect(function()
		local v = sw:GetAttribute("BEOn") == true
		if v ~= on then on = v paintSwitch() end
	end)
	sw:GetAttributeChangedSignal("BEReset"):Connect(function()
		if on == default then return end
		on = default
		paintSwitch()
		sw:SetAttribute("BEOn", on)
		if callback then callback(on) end
	end)
]==], "\tround(knob, 8)\n" },
	{ "\t\ton = not on\n", "\t\tsw:SetAttribute(\"BEOn\", on)\n", "\t\ton = not on\n" },
	{ "\tround(dot, 6)\n\thit.InputBegan", [==[	hit:SetAttribute("BEReset", 0)
	hit:GetAttributeChangedSignal("BEReset"):Connect(function()
		fill.Size = UDim2.fromScale((default - min) / (max - min), 1)
		value.Text = tostring(default)
		if callback then callback(default) end
	end)
]==], "\tround(dot, 6)\n" },
	{ "\tfunction Auth.timeLeft() return", "\tfunction Auth.expiry() return Auth.tier == \"premium\" and net.expiresAt or nil end\n", "" },
	-- Game Selector: new card view (Modules/UI/Polish.lua). The original LOAD function is kept and reused.
	{ "\tlocal presenceStatusLabel\n", "\tlocal runLoad\n\tlocal function remember(f) runLoad = f return f end\n", "" },
	{ "UDim2.new(0.5, -74, 1, -43), function()", "remember(", "UDim2.new(0.5, -74, 1, -43), " },
	{ "\t\tend, C.Accent)\n\t\tloadButton.TextSize = 11", ")", "\t\tend" },
	{ "line(loadButton, C.Accent).Transparency = 0.3\n", "\t\tif Core.SelectorCard then loadButton:Destroy() loadButton = nil end\n", "line(loadButton, C.Accent).Transparency = 0.3\n" },
	{ "\t\tfor _, it in ipairs(items) do\n", [==[		if Core.SelectorCard then
			for _, it in ipairs(items) do
				local card, thumb
				local function choose()
					selectedId, selectedCard, selectedThumb = it.Id, card, thumb
					M.selected = it.Id
				end
				card, thumb = Core.SelectorCard(modalList, it, {
					selected = it.Id == selectedId, color = stateColor(it.Compat), presence = presence,
					onSelect = function() if not loadBusy then choose() renderModal() end end,
					onLoad = function() if not loadBusy then choose() runLoad() end end,
				})
				if it.Id == selectedId then selectedCard, selectedThumb = card, thumb end
			end
		else
]==], "" },
	{ "\t\tif loadButton and loadButton.Parent then\n", "\t\tend\n", "" },
	{ "local desiredHeight = 142 + contentHeight + 10\n", "\t\tif Core.SelectorCard then desiredHeight = 82 + (count > 0 and count * 96 + (count - 1) * rowGap or 42) end\n", "local desiredHeight = 142 + contentHeight + 10\n" },
	{ "openModal(T(\"sel.title\"), 560,", "Core.SelectorCard and 460 or ", "openModal(T(\"sel.title\"), " },
	{ "modalList = scroller(panel, UDim2.new(1, -24, 1, -138), UDim2.fromOffset(12, 68))\n", "\t\tif Core.SelectorCard then modalList.Size = UDim2.new(1, -24, 1, -78) end\n", "modalList = scroller(panel, UDim2.new(1, -24, 1, -138), UDim2.fromOffset(12, 68))\n" },
	{ "presenceStatusLabel.Name = \"SelectorStatus\"\n", "\t\tif Core.SelectorCard then presenceStatusLabel.Size, presenceStatusLabel.Position, presenceStatusLabel.TextXAlignment = UDim2.new(0.5, -16, 0, 18), UDim2.new(0.5, 0, 0, 46), Enum.TextXAlignment.Right end\n", "presenceStatusLabel.Name = \"SelectorStatus\"\n" },
	-- the card shows Offline / player count, so the yellow header message is not needed
	{ "== true) then\n\t\t\tlocal failed = presence.countsOk == false and presence.countsStatus ~= nil", " and not Core.SelectorCard", "== true) then\n\t\t\tlocal failed = presence.countsOk == false and presence.countsStatus ~= nil" },
	{ "== true then return end\n\t\t\tlocal failed = presence.countsOk == false and presence.countsStatus ~= nil", " and not Core.SelectorCard", "== true then return end\n\t\t\tlocal failed = presence.countsOk == false and presence.countsStatus ~= nil" },
	-- Home game row
	{ "local summaryRow = box(homeSection, UDim2.new(1, 0, 0, 58), nil, C.Card, { BackgroundTransparency = 0.25 })\n", "\tsummaryRow.Name = \"BEGameRow\"\n", "local summaryRow = box(homeSection, UDim2.new(1, 0, 0, 58), nil, C.Card, { BackgroundTransparency = 0.25 })\n" },
	{ "summary.Text = it.Name .. \"  ·  v\" .. it.Version\n", "\t\t\tif Core.SelectorCard then summary.Text = it.Name end\n", "summary.Text = it.Name .. \"  ·  v\" .. it.Version\n" },
	{ "if gui.AbsoluteSize.X == 0 then gui:GetPropertyChangedSignal", [==[do -- HubV2 bridge
	local install, reload = ...
	if install then
		local ok, problem = pcall(install, {
			gui = gui, main = main, body = body, brand = brand, actions = actions, tabBar = tabBar, tabMore = tabMore,
			searchBox = searchBox, pages = pages, tabButtons = tabButtons, tabIcons = tabIcons, searchable = searchable,
			toasts = toasts, pill = pill, mainScale = mainScale, pillScale = pillScale, art = art, backdrop = backdrop,
			Settings = Settings, C = C, F = F, Loc = Loc, Core = Core, ThemeLibrary = ThemeLibrary, Accents = Accents,
			themeHooks = themeHooks, notify = notify, preview = preview, findTheme = findTheme, applyTheme = applyTheme,
			closeModal = closeModal, openThemes = openThemes, destroy = destroy, reload = reload,
			minimize = function() minimize() end, filter = function() filter() end,
			showTab = function(k) showTab(k) end, current = function() return current end,
			openModal = function(...) return openModal(...) end,
			hook = function(name, wrap)
				if name == "tween" then tween = wrap(tween) Core.UI.tween = tween
				elseif name == "showTab" then showTab = wrap(showTab) Core.Tabs.show = showTab
				elseif name == "openModal" then openModal = wrap(openModal) Core.Modal.open = openModal
				elseif name == "themePicker" then themePicker = wrap(themePicker)
				elseif name == "relayout" then relayout = wrap(relayout) end
			end,
		})
		if not ok then warn("[Brawl Empire] Hub V2 UI failed to install:", problem) end
	end
end

]==], "" },
}

local function reload(destroy)
	destroy()
	task.defer(function() compile(fetch(SELF_URL))() end)
end

local source = fetch(REPO .. HUB_COMMIT .. "/testhub.lua")
local ok, result = pcall(function()
	local patched = source
	for index, edit in ipairs(EDITS) do
		local anchor, insert, head = edit[1], edit[2], edit[3]
		local first, last = string.find(patched, anchor, 1, true)
		assert(first and not string.find(patched, anchor, last + 1, true), "anchor " .. index .. " not found exactly once")
		local cut = first - 1 + #head -- head is the part of the anchor that stays before the inserted text
		patched = string.sub(patched, 1, cut) .. insert .. string.sub(patched, cut + 1)
	end
	local shell = compile(fetch(REPO .. UI_COMMIT .. "/Modules/UI/Shell.lua"))()
	local polish = compile(fetch(REPO .. UI_COMMIT .. "/Modules/UI/Polish.lua"))()
	local panels = compile(fetch(REPO .. UI_COMMIT .. "/Modules/UI/Panels.lua"))()
	return { chunk = compile(patched), install = function(api)
		shell(api)
		polish(api) -- before panels: filters themes before their names are shown
		panels(api)
	end }
end)

if ok then return result.chunk(result.install, reload) end
warn("[Brawl Empire] Hub V2 not applied, loading the current hub: " .. tostring(result))
return compile(source)()
