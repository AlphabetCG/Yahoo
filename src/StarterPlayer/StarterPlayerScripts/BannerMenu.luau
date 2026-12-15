-- BannerMenu: the SUMMON screen (main menu). Lists the open banners (Config.Banners), shows the
-- featured unit, time left, chances (RATES popup) and pity progress, and pulls x1 / x10. The results
-- play in the CHARACTER SUMMON animation (SummonStage module). The server rolls (ServerScriptService.Banners
-- via the Summon remote).
-- ClientMain passes its UI helpers in (ui table), like PlayMenu.

local BannerMenu = {}

function BannerMenu.init(ui)
	local Config, Remote, PixelArt = ui.Config, ui.Remote, ui.PixelArt
	local make, label, pixelButton, pixelPanel, setButtonColor, fmt = ui.make, ui.label, ui.pixelButton, ui.pixelPanel, ui.setButtonColor, ui.fmt
	local C = ui.colors

	local W, H = 800, 560
	local profile = nil
	local selected = nil
	local busy = false

	local function now()
		return math.floor(workspace:GetServerTimeNow())
	end

	local function openBanners()
		local list = {}
		for _, id in ipairs(Config.BannerOrder) do
			if Config.BannerActive(id, now()) then table.insert(list, id) end
		end
		return list
	end

	-- ===== frame =====
	local dim = make("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.BLACK, BackgroundTransparency = 0.45,
		BorderSizePixel = 0, Text = "", AutoButtonColor = false, Visible = false,
	}, ui.popupGui)
	local panel = pixelPanel(dim, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Active = true })
	local scale = make("UIScale", { Scale = 1 }, panel)
	local function fit()
		local size = dim.AbsoluteSize
		if size.X > 0 then scale.Scale = math.min(1, (size.X - 24) / W, (size.Y - 24) / H) end
	end
	dim:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local header = ui.header(panel, "SUMMON", { y = 6, icon = "Star" })
	-- the player's Gems, on the left of the header (no +: the SHOP is a separate screen)
	local gemsLabel = select(2, ui.currencyBar(header, "Gem", UDim2.fromOffset(ui.theme.size.HEADER_OVERHANG + 8, 8), UDim2.fromOffset(170, 36), C.GEMS))
	local closeButton = pixelButton(panel, "X", UDim2.fromOffset(44, 44), UDim2.new(1, -34, 0, 32), 20, "danger")
	local message = label(panel, { Position = UDim2.new(0, 20, 1, -40), Size = UDim2.new(1, -40, 0, 26), TextSize = 17, TextColor3 = C.TEXT_DIM, Text = "" })
	local function say(text, color)
		message.Text = text or ""
		message.TextColor3 = color or C.TEXT_DIM
	end

	local tabs = make("Frame", { Position = UDim2.fromOffset(20, 72), Size = UDim2.fromOffset(200, 420), BackgroundTransparency = 1 }, panel)
	make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, tabs)
	local body = make("Frame", { Position = UDim2.fromOffset(236, 72), Size = UDim2.fromOffset(544, 430), BackgroundTransparency = 1 }, panel)

	-- sprite of a unit, `px` screen pixels per art pixel
	local function sprite(parent, name, px, center)
		local w, h = PixelArt.size(name)
		local holder = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = center,
			Size = UDim2.fromOffset(w * px, h * px), BackgroundTransparency = 1,
		}, parent)
		local scaler = make("Frame", { Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }, holder)
		make("UIScale", { Scale = px }, scaler)
		PixelArt.sprite(name).Parent = scaler
		return holder
	end

	local function percent(x)
		local p = x * 100
		if p >= 10 then return ("%.0f%%"):format(p) end
		if p >= 1 then return (("%.1f"):format(p):gsub("%.0$", "")) .. "%" end
		return (("%.2f"):format(p):gsub("0$", "")) .. "%"
	end

	local function timeLeft(banner)
		if not banner.EndsAt then return "ALWAYS AVAILABLE" end
		local left = math.max(0, banner.EndsAt - now())
		local d, h, m = left // 86400, (left % 86400) // 3600, (left % 3600) // 60
		if d > 0 then return ("ENDS IN %dD %dH"):format(d, h) end
		if h > 0 then return ("ENDS IN %dH %dM"):format(h, m) end
		return ("ENDS IN %dM"):format(m)
	end

	local show -- the banner page; defined below

	-- ===== rates popup =====
	local ratesBox = pixelPanel(panel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(480, 440), Visible = false, ZIndex = 20 })
	local ratesTitle = select(2, ui.header(ratesBox, "RATES", { y = 6, height = 44, textSize = 22 }))
	local ratesList = make("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 60), Size = UDim2.new(1, -32, 1, -130), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 21,
	}, ratesBox)
	make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, ratesList)
	local ratesClose = pixelButton(ratesBox, "OK", UDim2.fromOffset(140, 48), UDim2.new(0.5, 0, 1, -38), 20, "confirm")
	ratesClose.ZIndex = 21
	ratesClose.MouseButton1Click:Connect(function() ratesBox.Visible = false end)

	local function showRates(bannerId)
		local banner = Config.Banners[bannerId]
		ratesTitle.Text = string.upper(banner.Name) .. " - RATES"
		for _, c in ipairs(ratesList:GetChildren()) do
			if c:IsA("TextLabel") then c:Destroy() end
		end
		local order = 0
		local function line(text, color, size)
			order += 1
			label(ratesList, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, size + 8), Text = text, TextSize = size, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21 })
		end
		for _, row in ipairs(Config.BannerRates(bannerId)) do
			line(("%s   %s"):format(string.upper(row.Rarity), percent(row.Chance)), Config.Rarities[row.Rarity].Color, 18)
			for _, u in ipairs(row.Units) do
				local featured = banner.Featured and banner.Featured[row.Rarity] == u.Name
				local limited = Config.Units[u.Name] and Config.Units[u.Name].Limited
				line(("    %s%s%s   %s"):format(Config.DisplayName(u.Name), limited and " (LIMITED)" or "", featured and " (RATE UP)" or "", percent(u.Chance)), C.WHITE, 14)
			end
		end
		for rarity, limit in pairs(banner.Pity or {}) do
			if #Config.BannerPool(bannerId, rarity) > 0 then
				line(("Pity: a %s is guaranteed within %d pulls"):format(rarity, limit), C.TEXT_DIM, 13)
			end
		end
		ratesBox.Visible = true
	end

	-- ===== summon animation (SummonStage module: chest > reels > results) =====
	local pull -- defined below
	local stage = require(script.Parent:WaitForChild("SummonStage")).new(ui, panel, {
		Pull = function(count) pull(selected, count) end,
		Back = function() show() end, -- gems and pity counters changed
	})

	-- ===== banner page =====
	pull = function(bannerId, count)
		if busy then return end
		busy = true
		say("")
		local ok, success, result = pcall(function() return Remote.Summon:InvokeServer(bannerId, count) end)
		busy = false
		if not ok then
			say("Something went wrong, try again", C.RED)
		elseif not success then
			say(tostring(result or "Summon failed"), C.RED)
		elseif typeof(result) == "table" and result.Results then
			stage.play(result.Results, count, bannerId)
		end
	end

	local function showBanner(bannerId)
		for _, c in ipairs(body:GetChildren()) do c:Destroy() end
		local banner = Config.Banners[bannerId]
		local color = banner.Color or C.GOLD

		local art = make("Frame", { Size = UDim2.new(1, 0, 0, 230), BackgroundColor3 = color:Lerp(C.BLACK, 0.55), BorderSizePixel = 0, ClipsDescendants = true }, body)
		make("UIStroke", { Color = color, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, art)
		label(art, { Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 34), Text = string.upper(banner.Name), TextSize = 28, TextColor3 = C.WHITE, TextXAlignment = Enum.TextXAlignment.Left })
		label(art, { Position = UDim2.fromOffset(16, 44), Size = UDim2.new(1, -32, 0, 22), Text = timeLeft(banner), TextSize = 16, TextColor3 = C.GOLD, TextXAlignment = Enum.TextXAlignment.Left })

		-- featured unit (rarest), or a row of what can drop
		local featuredName, featuredRarity = nil, nil
		for rarity, name in pairs(banner.Featured or {}) do
			if Config.Units[name] and (not featuredRarity or Config.Rarities[rarity].Order > Config.Rarities[featuredRarity].Order) then
				featuredName, featuredRarity = name, rarity
			end
		end
		if featuredName then
			sprite(art, featuredName, 6, UDim2.new(0, 120, 0, 150))
			label(art, {
				Position = UDim2.fromOffset(230, 96), Size = UDim2.fromOffset(290, 30), TextSize = 18,
				-- a Limited unit (#25) only drops while this banner is on (the countdown is above)
				Text = Config.Units[featuredName].Limited and "LIMITED  -  RATE UP" or "RATE UP",
				TextColor3 = C.GOLD, TextXAlignment = Enum.TextXAlignment.Left,
			})
			label(art, {
				Position = UDim2.fromOffset(230, 124), Size = UDim2.fromOffset(290, 36), Text = Config.DisplayName(featuredName), TextSize = 30,
				TextColor3 = Config.Rarities[featuredRarity].Color, TextXAlignment = Enum.TextXAlignment.Left,
			})
			label(art, {
				Position = UDim2.fromOffset(230, 160), Size = UDim2.fromOffset(290, 24),
				Text = ("%s - %d%% of %s pulls"):format(string.upper(featuredRarity), math.floor((banner.RateUp or 0.5) * 100 + 0.5), featuredRarity), TextSize = 14,
				TextColor3 = C.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left,
			})
		else
			-- the PREVIEW_COUNT rarest units that can drop, spread across the box (RATES lists them all)
			local PREVIEW_COUNT = 4
			local shown = {}
			for _, row in ipairs(Config.BannerRates(bannerId)) do -- rarest first
				for _, u in ipairs(row.Units) do
					if #shown < PREVIEW_COUNT then table.insert(shown, u.Name) end
				end
			end
			for i, name in ipairs(shown) do
				sprite(art, name, 3, UDim2.new((i - 0.5) / #shown, 0, 0, 150))
			end
		end

		-- chances in one line
		local parts = {}
		for _, row in ipairs(Config.BannerRates(bannerId)) do
			table.insert(parts, ('<font color="#%s">%s %s</font>'):format(Config.Rarities[row.Rarity].Color:ToHex(), string.upper(row.Rarity), percent(row.Chance)))
		end
		label(body, { Position = UDim2.fromOffset(0, 240), Size = UDim2.new(1, -110, 0, 26), RichText = true, Text = table.concat(parts, "   "), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left })
		local ratesButton = pixelButton(body, "RATES", UDim2.fromOffset(100, 36), UDim2.new(1, -50, 0, 253), 15, "nav")
		ratesButton.MouseButton1Click:Connect(function() showRates(bannerId) end)

		-- pity progress: one stat bar per rarity with a pity, filling up as the guarantee gets closer
		local counters = profile and profile.Summon and profile.Summon.Pity and profile.Summon.Pity[bannerId] or {}
		local pityRow = 0
		for _, row in ipairs(Config.BannerRates(bannerId)) do
			local limit = banner.Pity and banner.Pity[row.Rarity]
			if limit and pityRow < 2 then
				local count = counters[row.Rarity] or 0
				local bar = ui.statBar(body, "Star", UDim2.fromOffset(0, 278 + pityRow * 30), UDim2.new(1, 0, 0, 26), Config.Rarities[row.Rarity].Color)
				bar.set(count / limit, ("%s GUARANTEED WITHIN %d PULLS"):format(string.upper(row.Rarity), limit - count))
				pityRow += 1
			end
		end

		-- pull buttons
		local gems = profile and profile.Gems or 0
		-- VIP pays less (Config.SummonCost; the server charges the same)
		local vip = ui.player:GetAttribute("Pass_VIP") == true
		local cost1, cost10 = Config.SummonCost(bannerId, 1, vip), Config.SummonCost(bannerId, 10, vip)
		-- SUMMON x1 (blue) and x10 (pink), the price next to a gem icon; grey when the player can't pay
		label(body, { Position = UDim2.fromOffset(0, 334), Size = UDim2.new(1, 0, 0, 20), Text = "SUMMON", TextSize = 18, TextColor3 = C.GOLD })
		local one = pixelButton(body, ("x1     %s"):format(fmt(cost1)), UDim2.fromOffset(250, 64), UDim2.new(0, 130, 0, 384), 26, "nav")
		local ten = pixelButton(body, ("x10     %s"):format(fmt(cost10)), UDim2.fromOffset(250, 64), UDim2.new(1, -130, 0, 384), 26, "special")
		setButtonColor(one, gems >= cost1 and "nav" or "disabled")
		setButtonColor(ten, gems >= cost10 and "special" or "disabled")
		ui.setIcon(one, "Gem", 3, nil, true)
		ui.setIcon(ten, "Gem", 3, nil, true)
		one.MouseButton1Click:Connect(function() pull(bannerId, 1) end)
		ten.MouseButton1Click:Connect(function() pull(bannerId, 10) end)
	end

	show = function()
		gemsLabel.Text = fmt(profile and profile.Gems or 0)
		for _, c in ipairs(tabs:GetChildren()) do
			if c:IsA("GuiButton") then c:Destroy() end
		end
		local list = openBanners()
		if not table.find(list, selected or "") then selected = list[1] end
		for i, id in ipairs(list) do
			local banner = Config.Banners[id]
			local tab = pixelButton(tabs, string.upper(banner.Name), UDim2.new(1, 0, 0, 56), UDim2.new(), 16)
			tab.AnchorPoint = Vector2.new(0, 0)
			tab.LayoutOrder = i
			tab.TextWrapped = true
			setButtonColor(tab, id == selected and "nav" or "neutral")
			tab.MouseButton1Click:Connect(function()
				selected = id
				ratesBox.Visible = false
				show()
			end)
		end
		if selected then showBanner(selected) end
	end

	local function close()
		dim.Visible = false
		ratesBox.Visible = false
		stage.hide()
	end
	closeButton.MouseButton1Click:Connect(close)

	-- ===== API for ClientMain =====
	local api = {}
	function api.open(bannerId)
		say("")
		selected = bannerId or selected
		dim.Visible = true
		fit()
		show()
	end
	function api.close()
		close()
	end
	function api.setProfile(p)
		profile = p
		if dim.Visible and not stage.isOpen() then show() end
		if dim.Visible then gemsLabel.Text = fmt(p.Gems or 0) end
	end
	return api
end

return BannerMenu
