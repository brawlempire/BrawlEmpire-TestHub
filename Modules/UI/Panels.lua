-- BRAWL EMPIRE | UI Panels V2: Settings page, pickers, modals, HUD behaviour and glass polish.
return function(api)
	local gui, main, pages, pill, toasts = api.gui, api.main, api.pages, api.pill, api.toasts
	local S, C, Loc, Core, ui2 = api.Settings, api.C, api.Loc, api.Core, api.ui2
	local ui, save = Core.UI, Core.save
	local new, box, label, icon, round, line = ui.new, ui.box, ui.label, ui.icon, ui.round, ui.line
	local UIS, Lighting = game:GetService("UserInputService"), game:GetService("Lighting")
	local T = Loc.T

	local en, es = {}, {}
	local function text(key, a, b) en["hub2." .. key], es["hub2." .. key] = a, b end
	text("general", "General", "General")
	text("preferences", "Preferences", "Preferencias")
	text("privacy", "Privacy & Account", "Privacidad y cuenta")
	text("language", "Language", "Idioma")
	text("language.d", "Interface language", "Idioma de la interfaz")
	text("theme", "Theme", "Tema")
	text("theme.d", "Colors and background", "Colores y fondo")
	text("hud", "HUD Button Style", "Estilo del botón HUD")
	text("hud.d", "Minimized capsule look", "Aspecto de la cápsula minimizada")
	text("changelog", "Changelog", "Cambios")
	text("changelog.d", "Recent test notes", "Notas de las pruebas recientes")
	text("change.1", "New sidebar, sub-tabs and detail panels.", "Nueva barra lateral, subpestañas y paneles de detalle.")
	text("change.2", "New Settings with theme and HUD pickers.", "Nuevos Ajustes con selectores de tema y HUD.")
	text("change.3", "Glass polish on Key System and Game Selector.", "Acabado de cristal en Key System y selector de juegos.")
	text("scale.menu", "Menu Scale", "Escala del menú")
	text("scale.overlay", "Overlay Scale", "Escala de cápsula")
	text("scale.popup", "Popup Scale", "Escala de ventanas")
	for _, k in ipairs({ "menu", "overlay", "popup" }) do en["hub2.scale." .. k .. ".d"], es["hub2.scale." .. k .. ".d"] = "Size in percent", "Tamaño en porcentaje" end
	text("auto", "Auto", "Auto")
	text("compact", "Compact Buttons", "Botones compactos")
	text("compact.d", "Icon-only sidebar", "Barra lateral solo con iconos")
	text("right", "Right-Handed Mode", "Modo diestro")
	text("right.d", "Sidebar on the right", "Barra lateral a la derecha")
	text("listview", "List View", "Vista de lista")
	text("listview.d", "One column instead of two", "Una columna en vez de dos")
	text("outside", "Touch Outside Menu", "Tocar fuera del menú")
	text("outside.d", "Play while the menu is open", "Jugar con el menú abierto")
	text("keep", "Keep HUD Visible", "Mantener HUD visible")
	text("keep.d", "Show capsule while open", "Ver la cápsula con el menú abierto")
	text("anim", "Animations", "Animaciones")
	text("anim.d", "Smooth transitions", "Transiciones suaves")
	text("opacity", "Menu Opacity", "Opacidad del menú")
	text("opacity.d", "From 40% to 100%", "De 40% a 100%")
	text("blur", "Background Blur", "Desenfoque de fondo")
	text("blur.d", "Off in Performance Mode", "Se apaga en modo rendimiento")
	text("notifications", "Notifications", "Notificaciones")
	text("notifications.d", "Opacity and touch behaviour", "Opacidad y comportamiento táctil")
	text("click", "Click-through", "Toques a través")
	text("click.d", "Touches pass through toasts", "Los toques atraviesan los avisos")
	text("test", "Test", "Probar")
	text("test.d", "Show a sample toast", "Muestra un aviso de ejemplo")
	text("hide", "Hide All HUD", "Ocultar todo el HUD")
	text("hide.d", "Tap the capsule spot to reopen", "Toca el sitio de la cápsula para abrir")
	text("hide.guide", "Tap here to reopen", "Toca aquí para reabrir")
	text("record", "Hide from recording", "Ocultar de la grabación")
	text("record.d", "RXRE-only capture protection", "Protección de captura exclusiva de RXRE")
	text("record.delta", "This feature is only for RXRE", "This feature is only for RXRE")
	text("record.pending", "RXRE detected · integration hook pending", "RXRE detectado · falta conectar la API")
	text("mute", "Disable Notifications", "Desactivar notificaciones")
	text("mute.d", "No toasts", "Sin avisos")
	text("sounds", "UI Sounds", "Sonidos de la interfaz")
	text("sounds.d", "Clicks and alerts", "Clics y alertas")
	text("afk", "Anti-AFK", "Anti-AFK")
	text("afk.d", "Prevent idle disconnects", "Evita desconexiones por inactividad")
	text("sub", "Subscription Information", "Información de suscripción")
	text("sub.d", "Plan and time left", "Plan y tiempo restante")
	text("plan", "Plan", "Plan")
	text("status", "Key status", "Estado de la key")
	text("left", "Time left", "Tiempo restante")
	text("expiry", "Expires", "Caduca")
	text("manage", "Manage key", "Gestionar key")
	text("resetui", "Reset UI Layout", "Restablecer diseño")
	text("reload", "Reload Interface", "Recargar interfaz")
	text("hud.wine", "Wine Glass", "Cristal vino")
	text("hud.cyan", "Dark + Cyan", "Oscuro + cian")
	text("hud.midnight", "Midnight", "Medianoche")
	text("hud.smoky", "Smoky Glass", "Cristal ahumado")
	text("hud.violet", "Violet", "Violeta")
	Loc.add("en", en)
	Loc.add("es", es)

	-- Extra solid theme presets (registered before the hub applies the saved theme)
	for _, p in ipairs({ { "Midnight", "05070F", "0E1630", "3B82F6", "22D3EE" }, { "Obsidian", "060607", "1C1016", "C81E45", "7A1228" } }) do
		table.insert(api.ThemeLibrary, { Id = p[1], Name = p[1], A = Color3.fromHex(p[2]), B = Color3.fromHex(p[3]), Image = "", Overlay = 0 })
		api.Accents[p[1]] = { p[4], p[5] }
	end

	local HUD = {
		wine = { "1A060C", "D52A4B", 0.12 }, cyan = { "07090C", "22D3EE", 0.05 }, midnight = { "070B1A", "3B82F6", 0.08 },
		smoky = { "24242A", "9CA3AF", 0.35 }, violet = { "150C28", "8B5CF6", 0.08 },
	}
	local HUD_ORDER = { "wine", "cyan", "midnight", "smoky", "violet" }

	local pillScale, mainScale = api.pillScale, api.mainScale
	local toastScale = new("UIScale", {}, toasts)
	local perfOn = false
	local blur = new("BlurEffect", { Name = "BrawlEmpire_Blur", Size = 14, Enabled = false }, Lighting)
	local blocker = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, Visible = false }, gui)
	blocker:SetAttribute("BESilentToggle", true)

	-- CAPSULE. With Hide All HUD the capsule's own open button covers the whole capsule as an invisible hitbox,
	-- and the close button is hidden so an unseen tap can never destroy the hub.
	local grip = pill:FindFirstChildOfClass("Frame")
	local openButton, closeButton
	for _, child in ipairs(pill:GetChildren()) do
		if child:IsA("TextButton") and child.Position.X.Offset == -72 then openButton = child end
		if child:IsA("TextButton") and child.Position.X.Offset == -37 then closeButton = child end
	end
	local openLayout = openButton and { openButton.Size, openButton.Position, openButton.ZIndex }
	local stroke = pill:FindFirstChildOfClass("UIStroke")
	local strokeAlpha = stroke and stroke.Transparency
	local guide = label(pill, "hub2.hide.guide", 10, UDim2.new(1, 0, 0, 20), nil, nil, true)
	guide.BackgroundColor3, guide.BackgroundTransparency = C.Bg, 0.15
	guide.TextXAlignment, guide.Visible = Enum.TextXAlignment.Center, false
	round(guide, 8)
	local guiding, guided, guideToken = false, false, 0

	local function autoScale()
		local s = gui.AbsoluteSize
		return math.floor(math.clamp(math.min(s.X / 820, s.Y / 460), 0.65, 1) * 20 + 0.5) / 20
	end
	local function paintPill()
		local style = HUD[S.HudStyle] or HUD.wine
		local accent = Color3.fromHex(style[2])
		-- if the capsule buttons are not found, leave the capsule visible rather than impossible to tap
		local hide = S.HideHUD and openButton ~= nil and closeButton ~= nil
		local showGuide = hide and guiding
		local veiled = hide and not guiding
		pill.BackgroundColor3, pill.BackgroundTransparency = Color3.fromHex(style[1]), veiled and 1 or style[3]
		if stroke then
			stroke.Color, stroke.Thickness = accent, showGuide and 3 or 1.4
			stroke.Transparency = veiled and 1 or (showGuide and 0 or strokeAlpha)
		end
		local above = S.PillY > 0.5
		guide.Position = UDim2.new(0, 0, above and 0 or 1, above and -26 or 6)
		guide.Visible = showGuide
		if grip then grip.Visible = not veiled end
		if closeButton then closeButton.Visible = not hide end
		if not openButton then return end
		openButton.BackgroundColor3 = accent
		openButton.BackgroundTransparency = hide and 1 or 0
		openButton.AutoButtonColor = not hide
		openButton.Size = hide and UDim2.fromScale(1, 1) or openLayout[1]
		openButton.Position = hide and UDim2.new() or openLayout[2]
		openButton.ZIndex = hide and 10 or openLayout[3]
		for _, child in ipairs(openButton:GetChildren()) do
			if child:IsA("GuiObject") then child.Visible = not hide end
		end
	end
	-- Shown once per activation: about 1.5 s of highlighted capsule before it turns invisible.
	local function startGuide()
		if guided or not S.HideHUD then return end
		guided, guiding, guideToken = true, true, guideToken + 1
		local token = guideToken
		paintPill()
		task.delay(1.5, function()
			if token ~= guideToken or not gui.Parent then return end
			guiding = false
			paintPill()
		end)
	end
	local function applyOpacity()
		local o = math.clamp(S.MenuOpacity, 40, 100) / 100
		main.BackgroundTransparency = 1 - o
		api.backdrop.BackgroundTransparency = 1 - o
		api.art.ImageTransparency = 1 - o
	end
	api.art:GetPropertyChangedSignal("ImageTransparency"):Connect(function()
		local o = math.clamp(S.MenuOpacity, 40, 100) / 100
		if api.art.ImageTransparency < 1 - o then api.art.ImageTransparency = 1 - o end
	end)

	local function apply()
		if S.MenuAuto then S.UIScale = autoScale() end
		if S.OverlayAuto then S.OverlayScale = autoScale() end
		if S.PopupAuto then S.PopupScale = autoScale() end
		mainScale.Scale = S.UIScale
		pillScale.Scale, toastScale.Scale = S.OverlayScale, S.OverlayScale
		toasts.Visible = not S.HideHUD
		blur.Enabled = S.BackgroundBlur and main.Visible and not perfOn
		blocker.Visible = main.Visible and not S.TouchOutside
		applyOpacity()
		paintPill()
		if main.Visible then
			pill.Position = UDim2.fromOffset(S.PillX * gui.AbsoluteSize.X, S.PillY * gui.AbsoluteSize.Y)
			pill.Visible = S.KeepHUD and not S.HideHUD
		end
	end
	main:GetPropertyChangedSignal("Visible"):Connect(function()
		task.defer(function()
			if gui.Parent then apply() end
		end)
	end)
	pill:GetPropertyChangedSignal("Visible"):Connect(function()
		task.defer(function() -- deferred: main.Visible is already final when this runs
			if gui.Parent and pill.Visible and not main.Visible then startGuide() end
		end)
	end)
	toasts.ChildAdded:Connect(function(holder)
		task.defer(function()
			local toast = holder:FindFirstChildOfClass("Frame")
			if not toast then return end
			toast.BackgroundTransparency = 1 - math.clamp(S.NotifyOpacity, 40, 100) / 100
			toast.Active = not S.NotifyClickThrough
		end)
	end)

	local function set(key, value)
		S[key] = value
		save()
		apply()
		ui2.refresh()
	end
	local function homeSwitch(key, value)
		for _, o in ipairs(pages.Home.frame:GetDescendants()) do
			if o:GetAttribute("BEKey") == key then o:SetAttribute("BEOn", value) end
		end
	end

	-- ROW BUILDERS: rounded icon badge + bold title + muted subtitle + right control
	local function srow(parent, ic, tint, key, width, onTap)
		local r = box(parent, UDim2.new(1, 0, 0, 46), nil, C.Card, { BackgroundTransparency = 0.3 })
		round(r, 10)
		line(r).Transparency = 0.7
		local badge = box(r, UDim2.fromOffset(28, 28), UDim2.fromOffset(8, 9), Color3.fromHex(tint))
		round(badge, 8)
		icon(badge, ic, 15, UDim2.fromOffset(7, 7), Color3.new(1, 1, 1))
		label(r, "hub2." .. key, 11, UDim2.new(1, -(52 + width), 0, 16), UDim2.fromOffset(44, 7), nil, true)
		label(r, "hub2." .. key .. ".d", 9, UDim2.new(1, -(52 + width), 0, 14), UDim2.fromOffset(44, 25), C.Muted)
		table.insert(api.searchable, { r, "", "hub2." .. key, "hub2." .. key .. ".d" })
		if onTap then
			local hit = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, r)
			hit.Activated:Connect(onTap)
		end
		return r
	end
	local function chevronRow(parent, ic, tint, key, value, onTap)
		local r = srow(parent, ic, tint, key, 100, onTap)
		local v = label(r, "", 10, UDim2.fromOffset(72, 46), UDim2.new(1, -96, 0, 0), C.Accent, true)
		v.Text, v.TextXAlignment = value or "", Enum.TextXAlignment.Right
		icon(r, "chevron", 13, UDim2.new(1, -20, 0.5, -6), C.Muted)
	end
	local function switchRow(parent, ic, tint, key, value, onChange)
		local r = srow(parent, ic, tint, key, 52)
		local on = value
		local sw = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(40, 22), Position = UDim2.new(1, -50, 0.5, -11), BackgroundColor3 = on and C.Accent or C.Border }, r)
		round(sw, 11)
		local knob = box(sw, UDim2.fromOffset(16, 16), UDim2.fromOffset(on and 21 or 3, 3), C.Text)
		round(knob, 8)
		sw.Activated:Connect(function()
			on = not on
			ui.tween(sw, { BackgroundColor3 = on and C.Accent or C.Border })
			ui.tween(knob, { Position = UDim2.fromOffset(on and 21 or 3, 3) })
			onChange(on)
		end)
	end
	local function toggleRow(parent, ic, tint, key, setting)
		switchRow(parent, ic, tint, key, S[setting], function(v) set(setting, v) end)
	end
	-- Executor capability is detected independently from the UI. Delta intentionally receives
	-- an informational disabled row; RXRE receives the setting control while its native adapter
	-- is being wired in a follow-up change. The saved preference is not proof of capture protection.
	local function executorName()
		for _, getter in ipairs({ identifyexecutor, getexecutorname }) do
			if type(getter) == "function" then
				local ok, name = pcall(getter)
				if ok and type(name) == "string" and name ~= "" then return string.lower(name) end
			end
		end
		return "unknown"
	end
	local EXECUTOR_NAME = executorName()
	local IS_RXRE = string.find(EXECUTOR_NAME, "rxre", 1, true) ~= nil
	local IS_DELTA = string.find(EXECUTOR_NAME, "delta", 1, true) ~= nil
	local function recordingRow(parent)
		if IS_RXRE then
			local r = srow(parent, "shield", "64748B", "record", 52)
			local on = S.HideFromRecording == true
			local sw = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(40, 22), Position = UDim2.new(1, -50, 0.5, -11), BackgroundColor3 = on and C.Accent or C.Border }, r)
			round(sw, 11)
			local knob = box(sw, UDim2.fromOffset(16, 16), UDim2.fromOffset(on and 21 or 3, 3), C.Text)
			round(knob, 8)
			sw.Activated:Connect(function()
				on = not on
				S.HideFromRecording = on
				save()
				ui.tween(sw, { BackgroundColor3 = on and C.Accent or C.Border })
				ui.tween(knob, { Position = UDim2.fromOffset(on and 21 or 3, 3) })
				-- TODO(RXRE): connect the documented native capture-protection API here.
			end)
			return
		end
		local r = srow(parent, "shield", "64748B", "record", 72)
		r.Size = UDim2.new(1, 0, 0, 66)
		for _, o in ipairs(r:GetChildren()) do
			if o:IsA("TextLabel") then
				o.TextColor3 = C.Muted
				if o.Position.Y.Offset == 25 then
					o.Text = T("hub2.record.delta")
					o.Size, o.TextWrapped, o.TextTruncate = UDim2.new(1, -124, 0, 36), true, Enum.TextTruncate.None
					o.TextYAlignment = Enum.TextYAlignment.Top
				end
			end
		end
		local state = label(r, IS_DELTA and "hub2.record.delta" or "hub2.record.delta", 8, UDim2.fromOffset(112, 28), UDim2.new(1, -118, 0.5, -14), C.Muted, true)
		state.TextWrapped = true
		state.BackgroundColor3, state.BackgroundTransparency = C.Second, 0.3
		state.TextXAlignment, state.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center
		round(state, 8)
	end
	local function stepRow(parent, key, setting, autoKey, low, high)
		local r = srow(parent, "sliders", "7C3AED", key, 148)
		local value, autoButton
		local function show()
			value.Text = math.floor(S[setting] * 100 + 0.5) .. "%"
			autoButton.BackgroundColor3 = S[autoKey] and C.Accent or C.Second
		end
		local function step(delta)
			S[autoKey] = false
			S[setting] = math.clamp(math.floor(S[setting] * 100 + delta + 0.5), low, high) / 100
			save()
			apply()
			show()
		end
		ui.button(r, "-", UDim2.fromOffset(26, 26), UDim2.new(1, -146, 0.5, -13), function() step(-5) end, C.Second)
		value = label(r, "", 10, UDim2.fromOffset(42, 26), UDim2.new(1, -118, 0.5, -13), nil, true)
		value.TextXAlignment = Enum.TextXAlignment.Center
		ui.button(r, "+", UDim2.fromOffset(26, 26), UDim2.new(1, -74, 0.5, -13), function() step(5) end, C.Second)
		autoButton = ui.button(r, "hub2.auto", UDim2.fromOffset(40, 26), UDim2.new(1, -46, 0.5, -13), function()
			S[autoKey] = true
			save()
			apply()
			show()
		end, C.Second)
		autoButton.TextSize = 9
		show()
	end
	local function sliderRow(parent, ic, tint, key, setting)
		local r = srow(parent, ic, tint, key, 132)
		local value = label(r, "", 10, UDim2.fromOffset(36, 46), UDim2.new(1, -42, 0, 0), C.Accent, true)
		local hit = box(r, UDim2.fromOffset(82, 30), UDim2.new(1, -130, 0.5, -15), nil, { Active = true })
		local bar = box(hit, UDim2.new(1, 0, 0, 4), UDim2.new(0, 0, 0.5, -2), C.Border)
		local fill = box(bar, UDim2.fromScale((S[setting] - 40) / 60, 1), nil, C.Accent)
		value.Text = S[setting] .. "%"
		hit.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
			local page = r:FindFirstAncestorOfClass("ScrollingFrame")
			if page then page.ScrollingEnabled = false end
			local function move(position)
				local ratio = math.clamp((position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
				S[setting] = math.floor(40 + 60 * ratio + 0.5)
				fill.Size, value.Text = UDim2.fromScale(ratio, 1), S[setting] .. "%"
				apply()
			end
			local changed, ended
			changed = UIS.InputChanged:Connect(function(i)
				if i == input or i.UserInputType == Enum.UserInputType.MouseMovement then move(i.Position) end
			end)
			ended = UIS.InputEnded:Connect(function(i)
				if i ~= input and i.UserInputType ~= input.UserInputType then return end
				changed:Disconnect()
				ended:Disconnect()
				if page then page.ScrollingEnabled = true end
				save()
			end)
			move(input.Position)
		end)
	end

	local function sheet(title, ic, width, height)
		local panel = api.openModal(title, width, height, ic)
		local scroll = ui.scroller(panel, UDim2.new(1, -16, 1, -48), UDim2.fromOffset(8, 42))
		ui.list(scroll, 6)
		return scroll, panel
	end

	local function changelog()
		local scroll = sheet("hub2.changelog", "info", 340, 220)
		for i = 1, 3 do
			local l = label(scroll, "hub2.change." .. i, 11, UDim2.new(1, -8, 0, 34), nil, C.Text)
			l.TextWrapped, l.TextTruncate = true, Enum.TextTruncate.None
		end
	end
	local function notifications()
		local scroll = sheet("hub2.notifications", "bell", 360, 220)
		sliderRow(scroll, "bell", "D97706", "opacity", "NotifyOpacity")
		toggleRow(scroll, "bell", "2563EB", "click", "NotifyClickThrough")
		local r = srow(scroll, "check", "059669", "test", 84)
		ui.button(r, "hub2.test", UDim2.fromOffset(72, 28), UDim2.new(1, -80, 0.5, -14), function()
			api.notify("hub2.notifications", "hub2.test.d", "Info")
		end, C.Accent)
	end
	local function subscription()
		local scroll = sheet("hub2.sub", "shield", 340, 230)
		local premium = Core.Auth.tier == "premium"
		local expires = premium and Core.Auth.expiry and Core.Auth.expiry()
		local ok, date = pcall(os.date, "!%Y-%m-%d %H:%M UTC", tonumber(expires or 0))
		for _, item in ipairs({
			{ "plan", T("tier." .. (premium and "premium" or "free")) },
			{ "status", T((Core.KeySystem.states[Core.Auth.state] or Core.KeySystem.states.Ready).title) },
			{ "left", premium and Core.Auth.timeText() or T("common.na") },
			{ "expiry", (expires and ok) and date or T("common.na") },
		}) do
			local r = box(scroll, UDim2.new(1, -4, 0, 28), nil, C.Card, { BackgroundTransparency = 0.3 })
			round(r, 8)
			label(r, "hub2." .. item[1], 10, UDim2.new(0.42, 0, 1, 0), UDim2.fromOffset(8, 0), C.Muted)
			local v = label(r, "", 10, UDim2.new(0.55, -8, 1, 0), UDim2.new(0.45, 0, 0, 0), nil, true)
			v.Text, v.TextXAlignment = tostring(item[2]), Enum.TextXAlignment.Right
		end
		ui.button(scroll, "hub2.manage", UDim2.new(1, -4, 0, 30), nil, function()
			api.closeModal()
			Core.KeySystem.open()
		end, C.Accent)
	end

	local function grid(title, ic, width, height)
		local scroll, panel = sheet(title, ic, width, height)
		local layout = scroll:FindFirstChildOfClass("UIListLayout")
		if layout then layout:Destroy() end
		new("UIGridLayout", { CellSize = UDim2.new(0.5, -6, 0, 84), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
		return scroll, panel
	end
	local function card(parent, selected, name, onTap)
		local b = new("TextButton", { Text = "", BackgroundColor3 = C.Card, AutoButtonColor = true }, parent)
		round(b, 10)
		line(b, selected and C.Accent or C.Border).Transparency = selected and 0 or 0.6
		local l = label(b, "", 10, UDim2.new(1, -30, 0, 18), UDim2.new(0, 8, 1, -20), nil, true)
		l.Text = name
		if selected then icon(b, "check", 14, UDim2.new(1, -20, 1, -18), C.Accent) end
		b.Activated:Connect(onTap)
		return b
	end
	local function themes()
		local scroll = grid("themes.title", "palette", 380, 320)
		for _, t in ipairs(api.ThemeLibrary) do
			local b = card(scroll, S.Theme == t.Id, t.Name, function()
				api.closeModal()
				api.applyTheme(t.Id)
				api.notify("themes.applied", t.Name, "Success")
			end)
			local view = api.preview(b, t, UDim2.new(1, -12, 1, -28), UDim2.fromOffset(6, 6))
			-- mini wireframe: top bar, sidebar and two cards
			for _, w in ipairs({ { 0.04, 0.08, 0.92, 0.14 }, { 0.04, 0.3, 0.18, 0.6 }, { 0.26, 0.3, 0.33, 0.45 }, { 0.62, 0.3, 0.34, 0.45 } }) do
				local bar = box(view, UDim2.fromScale(w[3], w[4]), UDim2.fromScale(w[1], w[2]), Color3.new(1, 1, 1), { BackgroundTransparency = 0.82, ZIndex = 2 })
				round(bar, 3)
			end
		end
	end
	local function hudStyles()
		local scroll = grid("hub2.hud", "image", 380, 310)
		for _, id in ipairs(HUD_ORDER) do
			local b = card(scroll, S.HudStyle == id, T("hub2.hud." .. id), function()
				api.closeModal()
				set("HudStyle", id)
				api.rebuildSettings()
			end)
			local style = HUD[id]
			local capsule = box(b, UDim2.new(1, -16, 0, 34), UDim2.fromOffset(8, 14), Color3.fromHex(style[1]))
			capsule.BackgroundTransparency = style[3]
			round(capsule, 17)
			line(capsule, Color3.fromHex(style[2]))
			round(box(capsule, UDim2.fromOffset(22, 22), UDim2.fromOffset(6, 6), Color3.fromHex(style[2])), 11)
			round(box(capsule, UDim2.fromOffset(46, 6), UDim2.fromOffset(34, 14), Color3.new(1, 1, 1)), 3)
		end
	end
	api.hook("themePicker", function() return themes end)

	local function language()
		local options = {}
		for _, item in ipairs(Loc.list()) do table.insert(options, { id = item.id, name = item.name, badge = item.id:upper() }) end
		Core.Modal.select({ title = "hub2.language", icon = "globe", current = Loc.Current, options = options, onSelect = function(id)
			if Loc.set(id) then task.defer(api.rebuildSettings) end
		end })
	end

	local function section(column, key)
		local s = box(column, UDim2.fromScale(1, 0), nil, nil, { AutomaticSize = Enum.AutomaticSize.Y })
		ui.list(s, 6)
		label(s, "hub2." .. key, 12, UDim2.new(1, 0, 0, 18), nil, C.Accent, true)
		return s
	end

	function api.rebuildSettings()
		local page = pages.Misc
		if not page then return end
		ui2.clear(page.left)
		ui2.clear(page.right)
		Core.Modules.pruneSearch()

		local g = section(page.left, "general")
		chevronRow(g, "globe", "2563EB", "language", Loc.Names[Loc.Current], language)
		chevronRow(g, "palette", "BE123C", "theme", api.findTheme(S.Theme).Name, themes)
		chevronRow(g, "image", "9333EA", "hud", T("hub2.hud." .. (HUD[S.HudStyle] and S.HudStyle or "wine")), hudStyles)
		chevronRow(g, "info", "0891B2", "changelog", nil, changelog)

		local a = section(page.left, "privacy")
		switchRow(a, "eye_off", "475569", "hide", S.HideHUD, function(v)
			guiding, guided, guideToken = false, false, guideToken + 1
			set("HideHUD", v)
			if v then
				task.delay(0.25, function() -- let the switch animate, then minimize so the guide can be seen
					if gui.Parent and S.HideHUD and main.Visible then api.minimize() end
				end)
			end
		end)
		recordingRow(a)
		switchRow(a, "bell", "B45309", "mute", not S.Notify, function(v)
			S.Notify = not v
			save()
			homeSwitch("quick.notify", S.Notify)
		end)
		switchRow(a, "bell", "0D9488", "sounds", S.UISounds, function(v)
			S.UISounds = v
			save()
			homeSwitch("settings.ui_sounds", v)
		end)
		switchRow(a, "shield", "15803D", "afk", S.AntiAFK ~= false, function(v)
			S.AntiAFK = v
			save()
		end)
		chevronRow(a, "key_round", "BE123C", "sub", Core.Auth.timeText() or T("tier.free"), subscription)

		local p = section(page.right, "preferences")
		stepRow(p, "scale.menu", "UIScale", "MenuAuto", 65, 100)
		stepRow(p, "scale.overlay", "OverlayScale", "OverlayAuto", 60, 120)
		stepRow(p, "scale.popup", "PopupScale", "PopupAuto", 60, 120)
		toggleRow(p, "badge", "4F46E5", "compact", "CompactButtons")
		toggleRow(p, "user", "0369A1", "right", "RightHanded")
		toggleRow(p, "sliders", "7E22CE", "listview", "ListView")
		toggleRow(p, "external_link", "0F766E", "outside", "TouchOutside")
		toggleRow(p, "eye", "1D4ED8", "keep", "KeepHUD")
		toggleRow(p, "zap", "CA8A04", "anim", "Animations")
		sliderRow(p, "image", "A21CAF", "opacity", "MenuOpacity")
		toggleRow(p, "star", "0284C7", "blur", "BackgroundBlur")
		chevronRow(p, "bell", "C2410C", "notifications", nil, notifications)

		local bottom = section(page.right, "settings")
		ui.button(bottom, "hub2.resetui", UDim2.new(1, 0, 0, 32), nil, function()
			for k, v in pairs({ UIScale = 0.85, OverlayScale = 0.85, PopupScale = 0.85, MenuAuto = false, OverlayAuto = false, PopupAuto = false,
				CompactButtons = false, RightHanded = false, ListView = false, MenuOpacity = 100, HideHUD = false, KeepHUD = false, PillX = 0.5, PillY = 0.1 }) do S[k] = v end
			main.Position = UDim2.fromScale(0.5, 0.5)
			save()
			apply()
			ui2.refresh()
			api.rebuildSettings()
		end, C.Second)
		ui.button(bottom, "hub2.reload", UDim2.new(1, 0, 0, 32), nil, function()
			if api.reload then api.reload(api.destroy) end
		end, C.Accent)
	end

	-- GLASS POLISH for Key System window, Game Selector panel and capsule (colors follow the active theme)
	local function glass(frame, z)
		if not frame or frame:FindFirstChild("BEGlass") then return end
		local shine = new("Frame", { Name = "BEGlass", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Accent, BackgroundTransparency = 0.86, ZIndex = z or 0, Active = false }, frame)
		round(shine, 14)
		new("UIGradient", { Rotation = 115, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 0.55) }) }, shine)
	end
	local function polishKey(layer)
		task.defer(function()
			for _, o in ipairs(layer:GetDescendants()) do
				if o:IsA("Frame") and o.ClipsDescendants and o.Active then glass(o) end
			end
		end)
	end
	gui.DescendantAdded:Connect(function(o)
		if o.Name == "KeySystem" then polishKey(o) end
		if o.Name == "SelectorThemeShade" then task.defer(function() if o.Parent then glass(o.Parent, o.ZIndex) end end) end
	end)
	new("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 155)), Rotation = 90 }, pill)

	local perfWatched = false
	local function watchPerf()
		if perfWatched then return end
		for _, o in ipairs(pages.Home.frame:GetDescendants()) do
			if o:GetAttribute("BEKey") == "quick.perf" then
				perfWatched = true
				o:GetAttributeChangedSignal("BEOn"):Connect(function()
					perfOn = o:GetAttribute("BEOn") == true
					apply()
				end)
			end
		end
	end

	table.insert(api.themeHooks, function()
		task.delay(0.4, function()
			if not gui.Parent then return end
			apply()
			if api.current() == "Misc" then api.rebuildSettings() end
		end)
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() task.defer(apply) end)
	gui.Destroying:Connect(function() blur:Destroy() end)

	api.hook("openModal", function(base)
		return function(...)
			local keep = S.UIScale
			S.UIScale = S.PopupScale
			local ok, panel, width, height = pcall(base, ...)
			S.UIScale = keep
			if not ok then error(panel, 0) end
			return panel, width, height
		end
	end)

	watchPerf()
	api.rebuildSettings()
	apply()
end
