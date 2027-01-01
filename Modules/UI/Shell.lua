-- BRAWL EMPIRE | UI Shell V2: sidebar rail, top bar, sub-tabs and drill-down detail panels.
-- Installed by HubV2.lua through a small bridge; it never touches Auth or game automation.
return function(api)
	local gui, main, body, pages = api.gui, api.main, api.body, api.pages
	local S, C, F, Loc, Core = api.Settings, api.C, api.F, api.Loc, api.Core
	local ui, tabBar, tabButtons, tabIcons = Core.UI, api.tabBar, api.tabButtons, api.tabIcons
	local new, box, label, icon, round, line = ui.new, ui.box, ui.label, ui.icon, ui.round, ui.line

	Loc.add("en", { ["hub2.themes"] = "Themes", ["hub2.settings"] = "Settings", ["hub2.reset"] = "Reset",
		["hub2.back"] = "< Back", ["hub2.home"] = "Home", ["hub2.enabled"] = "Enabled", ["hub2.preset"] = "Active Preset" })
	Loc.add("es", { ["hub2.themes"] = "Temas", ["hub2.settings"] = "Ajustes", ["hub2.reset"] = "Restablecer",
		["hub2.back"] = "< Volver", ["hub2.home"] = "Inicio", ["hub2.enabled"] = "Activado", ["hub2.preset"] = "Preset activo" })

	for k, v in pairs({ OverlayScale = 0.85, PopupScale = 0.85, MenuAuto = false, OverlayAuto = false, PopupAuto = false,
		HudStyle = "wine", CompactButtons = false, RightHanded = false, ListView = false, TouchOutside = true, KeepHUD = false,
		Animations = true, MenuOpacity = 100, BackgroundBlur = false, NotifyOpacity = 100, NotifyClickThrough = true, HideHUD = false }) do
		if type(S[k]) ~= type(v) then S[k] = v end
	end

	api.hook("tween", function(base)
		return function(o, props, t)
			if S.Animations == false then t = 0.001 end
			return base(o, props, t)
		end
	end)
	local function move(o, props, t)
		local tw = game:GetService("TweenService"):Create(o, TweenInfo.new(S.Animations and (t or 0.18) or 0.001, Enum.EasingStyle.Quart), props)
		tw:Play()
	end

	local function clear(parent)
		for _, child in ipairs(parent:GetChildren()) do
			if child:IsA("GuiObject") then child:Destroy() end
		end
	end
	local function textButton(parent, key, size, pos, callback, color)
		local b = ui.button(parent, key, size, pos, callback, color)
		b.TextSize = 11
		return b
	end

	-- TOP BAR
	local actions = api.actions
	clear(actions)
	local top = {}
	local function pill(key, ic, fn, wide)
		local b = new("TextButton", { Text = "", Size = UDim2.fromOffset(32, 32), BackgroundColor3 = C.Second, AutoButtonColor = true }, actions)
		round(b, 16)
		line(b, C.Accent).Transparency = 0.65
		local img = icon(b, ic, 14, UDim2.fromOffset(9, 9))
		local text = key and label(b, key, 10, UDim2.new(1, -30, 1, 0), UDim2.fromOffset(28, 0), nil, true)
		b.Activated:Connect(fn)
		table.insert(top, { b = b, img = img, text = text, wide = wide or 32 })
	end
	pill("hub2.themes", "palette", function() api.openThemes() end, 84)
	pill("hub2.settings", "settings", function() api.showTab("Misc") end, 92)
	pill(nil, "minus", function() api.minimize() end)
	pill(nil, "x", api.destroy)

	local sub = api.brand:FindFirstChild("Sub")
	if sub then
		sub.Size, sub.AutomaticSize, sub.TextTruncate = UDim2.fromOffset(0, 15), Enum.AutomaticSize.X, Enum.TextTruncate.None
		sub.BackgroundColor3, sub.BackgroundTransparency = C.Second, 0.15
		round(sub, 7)
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, sub)
	end

	-- RAIL + SUB-TABS
	local rail = box(main, UDim2.new(), UDim2.new(), C.Panel, { BackgroundTransparency = 0.2, ZIndex = 4 })
	round(rail, 12)
	line(rail, C.Accent).Transparency = 0.7
	local railList = ui.scroller(rail, UDim2.new(1, -8, 1, -48), UDim2.fromOffset(4, 4))
	railList.ScrollBarThickness = 0
	ui.list(railList, 4)
	local searchButton = ui.iconButton(rail, "search", UDim2.new(1, -8, 0, 34), UDim2.new(0, 4, 1, -38), function()
		api.searchBox.Visible = not api.searchBox.Visible
		api.filter()
		if api.searchBox.Visible then api.searchBox:CaptureFocus() end
	end, C.Second, 16)
	local subbar = ui.scroller(main, UDim2.new(), UDim2.new(), true)
	subbar.ZIndex = 4
	ui.list(subbar, 5, true)

	local function moduleOf(key) return key and string.match(key, "^(.-)/") end
	local function tabsOf(id)
		local keys = {}
		for key, b in pairs(tabButtons) do
			if moduleOf(key) == id and b.Parent then table.insert(keys, key) end
		end
		table.sort(keys, function(a, b) return tabButtons[a].LayoutOrder < tabButtons[b].LayoutOrder end)
		return keys
	end
	-- Module labels are derived from the common first word of their tab names.
	local function moduleName(id, keys)
		if id == "blox-fruits" then return "Blox Fruits", "Blox Fruits" end
		local word = keys[1] and string.match(tabButtons[keys[1]].Text, "^(%S+) ")
		for _, key in ipairs(keys) do
			if word and string.sub(tabButtons[key].Text, 1, #word + 1) ~= word .. " " then word = nil end
		end
		return word or string.upper(string.sub(id, 1, 8)), word
	end

	local lastInModule = {}
	local function entry(parent, text, image, selected, size, fn, compact)
		local b = new("TextButton", { Text = "", Size = size, BackgroundColor3 = selected and C.Accent or C.Second,
			BackgroundTransparency = selected and 0 or 0.45, AutoButtonColor = true }, parent)
		round(b, 9)
		local img = new("ImageLabel", { Size = UDim2.fromOffset(15, 15), BackgroundTransparency = 1, Image = image or "",
			Position = compact and UDim2.new(0.5, -7, 0.5, -7) or UDim2.new(0, 8, 0.5, -7), ImageColor3 = C.Text }, b)
		if not compact then
			local t = label(b, "", 10, UDim2.new(1, -32, 1, 0), UDim2.fromOffset(28, 0), selected and C.Text or C.Muted, true)
			t.Text = text
		elseif img.Image == "" then
			local t = label(b, "", 11, UDim2.fromScale(1, 1), nil, nil, true)
			t.Text, t.TextXAlignment = string.sub(text, 1, 2), Enum.TextXAlignment.Center
		end
		b.Activated:Connect(fn)
		return b
	end

	local function refresh()
		if not gui.Parent then return end
		clear(railList)
		clear(subbar)
		local current = api.current()
		local currentModule = moduleOf(current)
		local compact = S.CompactButtons
		local function base(key)
			if not tabButtons[key] then return end
			local displayName = key == "Misc" and "Settings" or tabButtons[key].Text
			entry(railList, displayName, tabIcons[key].Image, current == key, UDim2.new(1, 0, 0, 36),
				function() api.showTab(key) end, compact)
		end
		base("Home")
		base("Player")
		local ids, seen = {}, {}
		for key in pairs(tabButtons) do
			local id = moduleOf(key)
			if id and not seen[id] then seen[id] = true table.insert(ids, id) end
		end
		table.sort(ids)
		for _, id in ipairs(ids) do
			local keys = tabsOf(id)
			if keys[1] then
				local name = moduleName(id, keys)
				entry(railList, name, tabIcons[keys[1]].Image, currentModule == id, UDim2.new(1, 0, 0, 36), function()
					local last = lastInModule[id]
					api.showTab(last and pages[last] and last or keys[1])
				end, compact)
			end
		end
		base("Misc")
		if currentModule then
			lastInModule[currentModule] = current
			local keys = tabsOf(currentModule)
			local _, prefix = moduleName(currentModule, keys)
			for _, key in ipairs(keys) do
				local text = tabButtons[key].Text
				if prefix then text = string.sub(text, #prefix + 2) end
				local b = entry(subbar, text, tabIcons[key].Image, current == key, UDim2.fromOffset(0, 28), function() api.showTab(key) end)
				b.AutomaticSize = Enum.AutomaticSize.X
				new("UIPadding", { PaddingRight = UDim.new(0, 10) }, b)
				local t = b:FindFirstChildOfClass("TextLabel")
				t.Size, t.AutomaticSize, t.TextTruncate = UDim2.new(0, 0, 1, 0), Enum.AutomaticSize.X, Enum.TextTruncate.None
			end
		end
	end

	local function layout()
		if not gui.Parent then return end
		local s = gui.AbsoluteSize
		local w, h = math.min(s.X - 16, 720), math.min(s.Y - 16, 440)
		local railW = S.CompactButtons and 46 or 104
		local x = S.RightHanded and 6 or railW + 12
		local cw = w - railW - 18
		rail.Position = UDim2.fromOffset(S.RightHanded and w - railW - 6 or 6, 54)
		rail.Size = UDim2.fromOffset(railW, h - 60)
		local inModule = moduleOf(api.current()) ~= nil
		local y = inModule and 88 or 54
		subbar.Visible = inModule
		subbar.Position, subbar.Size = UDim2.fromOffset(x, 54), UDim2.fromOffset(cw, 30)
		body.Position, body.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(cw, h - y - 6)
		api.searchBox.Size = UDim2.fromOffset(math.min(220, cw), 30)
		api.searchBox.Position = UDim2.fromOffset(x + cw - math.min(220, cw), y) -- top: the phone keyboard covers the bottom
		searchButton.BackgroundColor3 = C.Second
		local narrow, total = w < 560, 0
		for _, item in ipairs(top) do
			local width = narrow and 32 or item.wide
			item.b.Size = UDim2.fromOffset(width, 32)
			if item.text then item.text.Visible = not narrow end
			total = total + width + 4
		end
		actions.Size, actions.Position = UDim2.fromOffset(total, 32), UDim2.new(1, -(total + 6), 0, 10)
		local two = cw >= 440 and not S.ListView
		for _, p in pairs(pages) do
			p.layout.FillDirection = two and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
			p.left.Size = two and UDim2.new(p.ratio, -4, 0, 0) or UDim2.fromScale(1, 0)
			p.right.Size = two and UDim2.new(1 - p.ratio, -4, 0, 0) or UDim2.fromScale(1, 0)
			p.right.LayoutOrder = (p.hero and not two) and p.left.LayoutOrder - 1 or p.rightOrder
		end
	end

	-- DRILL-DOWN DETAIL: existing rows are MOVED into the panel and moved back, so their callbacks stay untouched.
	local detail
	local function closeDetail()
		if not detail then return end
		local d = detail
		detail = nil
		for i = #d.moved, 1, -1 do
			local m = d.moved[i]
			if m.parent and m.parent.Parent then
				m.object.Parent, m.object.Position, m.object.Size = m.parent, m.position, m.size
			end
		end
		d.frame:Destroy()
		body.Visible = true
		subbar.Visible = moduleOf(api.current()) ~= nil
	end
	local function openDetail(spec)
		closeDetail()
		api.searchBox.Visible = false
		api.filter()
		local d = { moved = {} }
		detail = d
		local pos, size = body.Position, UDim2.new(0, body.Size.X.Offset, 0, body.Size.Y.Offset + body.Position.Y.Offset - 54)
		d.frame = box(main, size, UDim2.fromOffset(pos.X.Offset + 24, 54), C.Bg, { ZIndex = 6, Active = true, BackgroundTransparency = 0.04, ClipsDescendants = true })
		round(d.frame, 12)
		line(d.frame, C.Accent).Transparency = 0.5
		body.Visible, subbar.Visible = false, false
		local function moveTo(object, parent, position, newSize)
			table.insert(d.moved, { object = object, parent = object.Parent, position = object.Position, size = object.Size })
			object.Parent = parent
			if position then object.Position = position end
			if newSize then object.Size = newSize end
		end
		local title = label(d.frame, "", 14, UDim2.new(1, -210, 0, 20), UDim2.fromOffset(12, 6), nil, true)
		Loc.bind(title, spec.title)
		local resets = {}
		local rows = { spec.row }
		for _, r in ipairs(spec.subs) do table.insert(rows, r) end
		for _, r in ipairs(rows) do
			for _, o in ipairs(r:GetDescendants()) do
				if o:GetAttribute("BEReset") then table.insert(resets, o) end
			end
		end
		if resets[1] or spec.reset then
			textButton(d.frame, "hub2.reset", UDim2.fromOffset(84, 22), UDim2.fromOffset(12, 28), function()
				for _, o in ipairs(resets) do o:SetAttribute("BEReset", o:GetAttribute("BEReset") + 1) end
				if spec.reset then spec.reset() end
			end, C.Second)
		end
		if spec.control then
			local holder = box(d.frame, UDim2.fromOffset(180, 36), UDim2.new(1, -190, 0, 10))
			if spec.control:GetAttribute("BEKey") then label(holder, "hub2.enabled", 10, UDim2.new(1, -110, 1, 0), nil, C.Muted, true) end
			local cw, ch = spec.control.Size.X.Offset, spec.control.Size.Y.Offset
			moveTo(spec.control, holder, UDim2.new(1, -cw, 0.5, -ch / 2))
		end
		local y = 56
		if spec.presets then
			local bar = ui.scroller(d.frame, UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, y), true)
			ui.list(bar, 6, true)
			label(bar, "hub2.preset", 10, UDim2.fromOffset(90, 28), nil, C.Muted, true)
			for _, preset in ipairs(spec.presets) do textButton(bar, preset.name, UDim2.fromOffset(90, 28), nil, preset.apply, C.Card) end
			y = y + 36
		end
		local scroll = ui.scroller(d.frame, UDim2.new(1, -16, 1, -(y + 44)), UDim2.fromOffset(8, y))
		local columns = box(scroll, UDim2.new(1, -6, 0, 0), nil, nil, { AutomaticSize = Enum.AutomaticSize.Y })
		local two = size.X.Offset >= 420 and not S.ListView
		ui.list(columns, 8, two)
		local cols = {}
		for i = 1, 2 do
			cols[i] = box(columns, two and UDim2.new(0.5, -4, 0, 0) or UDim2.fromScale(1, 0), nil, nil, { AutomaticSize = Enum.AutomaticSize.Y })
			ui.list(cols[i], 6)
		end
		for i, r in ipairs(spec.subs) do
			r.Visible = true
			moveTo(r, cols[(i - 1) % 2 + 1])
		end
		textButton(d.frame, "hub2.home", UDim2.fromOffset(96, 30), UDim2.new(0, 10, 1, -36), function() api.showTab("Home") end, C.Second)
		textButton(d.frame, "hub2.back", UDim2.fromOffset(96, 30), UDim2.new(1, -106, 1, -36), closeDetail, C.Accent)
		move(d.frame, { Position = UDim2.fromOffset(pos.X.Offset, 54) })
	end

	-- Opt-in API for modules: Core.UI.configurable(row, { title, subs = { row, ... }, control, reset, presets })
	local function configurable(row, spec)
		if row:GetAttribute("BEConfig") then return end
		row:SetAttribute("BEConfig", true)
		local control, title
		for _, child in ipairs(row:GetChildren()) do
			if child:IsA("TextButton") then control = child end
			if child:IsA("TextLabel") and not title then title = child end
		end
		spec.row, spec.control = row, spec.control or control
		local width = spec.control and spec.control.Size.X.Offset or 0
		if title then title.Size = UDim2.new(1, -(width + 56), 0, title.Size.Y.Offset) end
		ui.iconButton(row, "sliders", UDim2.fromOffset(30, 30), UDim2.new(1, -(width + 44), 0.5, -15), function() openDetail(spec) end, C.Second, 14)
	end
	ui.configurable = configurable

	-- RCU rows that have sub-settings, matched by row name. The RCU module itself is not modified.
	local GROUPS = {
		{ main = "Start Farm 4/4", subs = { "Mark next farm corner", "Farm spacing", "Stop Farm", "Clear farm corners" } },
		{ main = "Toggle automatic planting", subs = { "Preview planting plan", "Plant one minion", "Plant a batch" } },
		{ main = "Sell selected item", subs = { "Market item", "Minimum market price", "Refresh market snapshot" } },
	}
	local function findRow(prefix, root)
		for _, item in ipairs(api.searchable) do
			if type(item[3]) == "string" and string.sub(item[3], 1, #prefix) == prefix and item[1]:IsDescendantOf(root) then return item[1] end
		end
	end
	local function decorate()
		for _, p in pairs(pages) do
			for _, group in ipairs(GROUPS) do
				local row = findRow(group.main, p.frame)
				if row and not row:GetAttribute("BEConfig") then
					local subs = {}
					for _, name in ipairs(group.subs) do
						local r = findRow(name, p.frame)
						if r then table.insert(subs, r) end
					end
					if subs[1] then configurable(row, { title = group.main, subs = subs }) end
				end
			end
		end
	end

	local queued = false
	local function update()
		if queued then return end
		queued = true
		task.defer(function()
			queued = false
			refresh()
			layout()
			decorate()
		end)
	end

	api.hook("showTab", function(base)
		return function(name)
			closeDetail()
			base(name)
			if name == "Misc" and api.rebuildSettings then api.rebuildSettings() end
			refresh()
			layout()
			decorate()
		end
	end)
	api.hook("relayout", function(base)
		return function()
			closeDetail()
			base()
			layout()
			update()
		end
	end)
	tabBar.ChildAdded:Connect(update)
	tabBar.ChildRemoved:Connect(update)
	Loc.onChange(update)
	table.insert(api.themeHooks, update)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)

	tabBar.Visible = false
	api.tabMore.Parent = nil
	api.ui2 = { refresh = update, layout = layout, move = move, clear = clear, closeDetail = closeDetail }
	update()
end
