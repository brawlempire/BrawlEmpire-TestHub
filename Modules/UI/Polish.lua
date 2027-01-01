-- BRAWL EMPIRE | Hub V2 polish: theme list, Game Selector card and Home game row.
-- Visual only: loading, selection and Key System gating stay in testhub.lua.
return function(api)
	local S, C, Loc, Core, pages = api.Settings, api.C, api.Loc, api.Core, api.pages
	local ui, T = Core.UI, Loc.T
	local new, box, label, round, line = ui.new, ui.box, ui.label, ui.round, ui.line

	Loc.add("en", { ["hub2.load"] = "LOAD", ["hub2.retry"] = "RETRY", ["hub2.locked"] = "LOCKED",
		["hub2.elsewhere"] = "OTHER GAME" })
	Loc.add("es", { ["hub2.load"] = "CARGAR", ["hub2.retry"] = "REINTENTAR", ["hub2.locked"] = "BLOQUEADO",
		["hub2.elsewhere"] = "OTRO JUEGO" })

	-- THEMES removed from Hub V2; a saved removed theme falls back to Wine Red before the hub applies it
	local REMOVED = { Rakuzan = true, BlackHole = true, Ninja = true, Cyberpunk = true, BlackRed = true }
	for i = #api.ThemeLibrary, 1, -1 do
		if REMOVED[api.ThemeLibrary[i].Id] then table.remove(api.ThemeLibrary, i) end
	end
	if REMOVED[S.Theme] then
		S.Theme = "WineRed"
		Core.save()
	end

	-- OFFICIAL GAME ICONS: GameIcon thumbnail first; if Roblox does not deliver it,
	-- the experience's own icon asset (IconImageAssetId). Never a placeholder.
	local iconReady, iconFallback, iconBusy = {}, {}, {}

	local function thumbnailUri(gameId)
		return "rbxthumb://type=GameIcon&id=" .. tostring(gameId) .. "&w=150&h=150"
	end

	function Core.GameIconUri(gameId)
		return iconReady[gameId] or iconFallback[gameId] or thumbnailUri(gameId)
	end

	local function fetch(uri) -- bounded: a PreloadAsync that never returns is abandoned after 4 s
		local success, finished = false, false
		local deadline = os.clock() + 4
		task.spawn(function()
			local ok, err = pcall(function()
				local probe = Instance.new("ImageLabel")
				probe.Image = uri
				game:GetService("ContentProvider"):PreloadAsync({ probe }, function(_, status)
					if status == Enum.AssetFetchStatus.Success then success = true end
				end)
				probe:Destroy()
			end)
			if not ok then warn("[BrawlEmpire][Icons] preload error: " .. tostring(err)) end
			finished = true
		end)
		while not finished and os.clock() < deadline do task.wait(0.1) end
		return success
	end

	function Core.ResolveGameIcon(gameId, placeId)
		if iconReady[gameId] then return true end
		if iconBusy[gameId] then
			local deadline = os.clock() + 9
			while iconBusy[gameId] and os.clock() < deadline do task.wait(0.1) end
			return iconReady[gameId] ~= nil
		end
		iconBusy[gameId] = true
		local ok, err = pcall(function()
			local uri = thumbnailUri(gameId)
			if fetch(uri) then
				iconReady[gameId] = uri
				return
			end
			warn("[BrawlEmpire][Icons] GameIcon thumbnail not delivered for " .. tostring(gameId))
			if not placeId then return end
			local info = game:GetService("MarketplaceService"):GetProductInfo(placeId)
			local imageId = info and tonumber(info.IconImageAssetId)
			if imageId and imageId > 0 then
				local asset = "rbxassetid://" .. tostring(imageId)
				iconFallback[gameId] = asset
				if fetch(asset) then iconReady[gameId] = asset end
			end
		end)
		iconBusy[gameId] = nil
		if not ok then warn("[BrawlEmpire][Icons] " .. tostring(gameId) .. ": " .. tostring(err)) end
		return iconReady[gameId] ~= nil
	end

	-- GAME SELECTOR CARD: o = { selected, color, presence, onSelect, onLoad }
	function Core.SelectorCard(parent, it, o)
		local card = box(parent, UDim2.new(1, -8, 0, 96), nil, C.Second, { BackgroundTransparency = 0.12 })
		round(card, 14)
		local stroke = line(card, o.selected and C.Accent or C.Border)
		stroke.Transparency = o.selected and 0.1 or 0.6
		card:SetAttribute("ModuleId", it.Id)

		-- Use only the official Roblox game icon. No initials, generated artwork,
		-- place thumbnail, or gameplay screenshot is substituted if the icon is delayed.
		local thumb = new("ImageLabel", {
			Name = "OfficialGameIcon",
			Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(12, 16),
			BackgroundColor3 = C.Panel, BackgroundTransparency = 0.05,
			ScaleType = Enum.ScaleType.Fit, Image = "", ImageTransparency = 0,
			ImageColor3 = Color3.new(1, 1, 1), ZIndex = 1,
		}, card)
		round(thumb, 12)

		local gameId = it.GameIds and it.GameIds[1]
		if gameId then
			thumb.Image = Core.GameIconUri(gameId)
			thumb:SetAttribute("IconStatus", "loading")
			task.spawn(function()
				local loaded = Core.ResolveGameIcon(gameId, it.PlaceIds and it.PlaceIds[1])
				if thumb.Parent then
					thumb.Image = Core.GameIconUri(gameId)
					thumb:SetAttribute("IconStatus", loaded and "loaded" or "pending")
				end
			end)
		else
			thumb:SetAttribute("IconStatus", "unavailable")
		end

		label(card, it.Name, 13, UDim2.new(1, -196, 0, 20), UDim2.fromOffset(88, 14), C.Text, true)
		label(card, "v" .. tostring(it.Version) .. "  ·  " .. T("tier." .. it.Tier), 9, UDim2.new(1, -196, 0, 14), UDim2.fromOffset(88, 37), C.Muted)

		-- Visual only: the real GameId/PlaceId check stays in Core.Modules.load
		local here = table.find(it.GameIds, game.GameId) ~= nil or table.find(it.PlaceIds, game.PlaceId) ~= nil

		local function badge(x, width, str, color)
			local b = box(card, UDim2.fromOffset(width, 20), UDim2.fromOffset(x, 62), color, { BackgroundTransparency = 0.85 })
			round(b, 10)
			round(box(b, UDim2.fromOffset(6, 6), UDim2.fromOffset(8, 7), color), 3)
			label(b, "", 8, UDim2.new(1, -20, 1, 0), UDim2.fromOffset(18, 0), color, true).Text = str
		end
		badge(88, 90, string.upper(here and T("status." .. it.Compat) or T("hub2.elsewhere")), here and o.color or C.Muted)

		-- Live users: counts.games[moduleId][gameId], else counts.counts[moduleId], else 0
		local counts = o.presence or {}
		local perGame = gameId and counts.games and counts.games[it.Id]
		local raw = (perGame and perGame[tostring(gameId)]) or (counts.counts and counts.counts[it.Id])
		ui.icon(card, "user", 14, UDim2.fromOffset(188, 65), C.Green)
		label(card, "", 11, UDim2.fromOffset(48, 20), UDim2.fromOffset(206, 62), C.Green, true).Text = tostring(tonumber(raw) or 0)

		local hit = new("TextButton", { Text = "", BackgroundTransparency = 1, AutoButtonColor = false,
			Size = UDim2.fromScale(1, 1), ZIndex = 2 }, card)
		hit.Activated:Connect(o.onSelect)

		local enabled = here and (it.Compat == "active" or it.Compat == "compatible" or it.Compat == "error")
		local key = (here and it.Compat == "error") and "hub2.retry" or it.Compat == "locked" and "hub2.locked" or "hub2.load"
		local load = ui.button(card, key, UDim2.fromOffset(88, 36), UDim2.new(1, -100, 0, 14), function()
			if enabled then o.onLoad() end
		end, enabled and C.Accent or C.Card)
		load.ZIndex, load.TextSize, load.Active, load.AutoButtonColor = 3, 11, enabled, enabled
		return card, thumb
	end

	-- HOME: taller game row so the name can use two lines
	for _, row in ipairs(pages.Home.left:GetDescendants()) do
		if row.Name == "BEGameRow" then
			row.Size = UDim2.new(1, 0, 0, 86)
			local labels = {}
			for _, child in ipairs(row:GetChildren()) do
				if child:IsA("TextLabel") then
					table.insert(labels, child)
				elseif child:IsA("TextButton") then
					child.Size, child.Position = UDim2.fromOffset(78, 28), UDim2.new(1, -86, 1, -36)
				elseif child:IsA("ImageLabel") then
					child.Position = child.Size.X.Offset == 30 and UDim2.fromOffset(14, 11) or UDim2.fromOffset(9, 6)
				end
			end
			table.sort(labels, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
			local name, status = labels[1], labels[2]
			if name then
				name.Position, name.Size = UDim2.fromOffset(56, 8), UDim2.new(1, -62, 0, 36)
				name.TextWrapped = true
			end
			if status then
				status.Position, status.Size = UDim2.fromOffset(9, 54), UDim2.new(1, -101, 0, 26)
				status.TextWrapped = true
			end
		end
	end
	if Core.Selector then Core.Selector.refresh() end
end
