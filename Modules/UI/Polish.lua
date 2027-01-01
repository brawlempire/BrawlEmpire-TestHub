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

	-- GAME SELECTOR CARD: o = { selected, color, presence, onSelect, onLoad }
	function Core.SelectorCard(parent, it, o)
		local card = box(parent, UDim2.new(1, -8, 0, 96), nil, C.Second, { BackgroundTransparency = 0.12 })
		round(card, 14)
		local stroke = line(card, o.selected and C.Accent or C.Border)
		stroke.Transparency = o.selected and 0.1 or 0.6
		card:SetAttribute("ModuleId", it.Id)

		local thumb = new("ImageLabel", {
			Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(12, 16),
			BackgroundColor3 = C.Panel, BackgroundTransparency = 0.05,
			ScaleType = Enum.ScaleType.Crop, Image = "", ImageTransparency = 0,
			ImageColor3 = Color3.new(1, 1, 1), ZIndex = 1,
		}, card)
		round(thumb, 12)

		-- Always render a recognizable fallback first. It remains visible until Roblox confirms
		-- that one of the thumbnail candidates actually loaded (assignment alone is not proof).
		local initials = it.Id == "blox-fruits" and "BF"
			or it.Id == "untitled-boxing-game" and "UBG"
			or string.upper(string.sub(tostring(it.Name or "BE"), 1, 2))
		local fallback = new("TextLabel", {
			Name = "GameIconFallback", Size = UDim2.fromOffset(64, 64),
			Position = UDim2.fromOffset(12, 16), BackgroundColor3 = C.Panel,
			BackgroundTransparency = 0.04, Text = initials, TextColor3 = C.Text,
			TextSize = initials == "UBG" and 14 or 18, Font = Enum.Font.GothamBold,
			TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center,
			TextWrapped = true, ZIndex = 3, Active = false,
		}, card)
		round(fallback, 12)
		line(fallback, C.Accent).Transparency = 0.45

		local gameId = it.GameIds[1] or (it.PlaceIds[1] == game.PlaceId and game.GameId) or nil
		local candidates = {}
		local function addCandidate(uri)
			if type(uri) ~= "string" or uri == "" then return end
			if not table.find(candidates, uri) then table.insert(candidates, uri) end
		end
		if gameId then
			addCandidate("rbxthumb://type=GameIcon&id=" .. tostring(gameId) .. "&w=150&h=150")
		end
		if it.PlaceIds and it.PlaceIds[1] then
			addCandidate("rbxthumb://type=Asset&id=" .. tostring(it.PlaceIds[1]) .. "&w=150&h=150")
		end
		if gameId then
			addCandidate("rbxthumb://type=GameThumbnail&id=" .. tostring(gameId) .. "&w=256&h=144")
		end

		local iconGeneration = 0
		local function loadIconCandidate(index)
			if not thumb.Parent then return end
			iconGeneration += 1
			local generation = iconGeneration
			local uri = candidates[index]
			if not uri then
				pcall(function() thumb.Image = "" end)
				fallback.Visible = true
				thumb:SetAttribute("IconStatus", "fallback")
				return
			end
			local assigned = pcall(function() thumb.Image = uri end)
			if not assigned then
				task.defer(function() if thumb.Parent and generation == iconGeneration then loadIconCandidate(index + 1) end end)
				return
			end
			thumb:SetAttribute("IconStatus", "loading")
			task.spawn(function()
				local deadline = os.clock() + 4
				repeat
					if not thumb.Parent or generation ~= iconGeneration then return end
					local loaded = false
					pcall(function() loaded = thumb.IsLoaded end)
					if loaded then
						fallback.Visible = false
						thumb:SetAttribute("IconStatus", "loaded")
						return
					end
					task.wait(0.2)
				until os.clock() >= deadline
				if thumb.Parent and generation == iconGeneration then
					loadIconCandidate(index + 1)
				end
			end)
		end
		task.defer(function() loadIconCandidate(1) end)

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
