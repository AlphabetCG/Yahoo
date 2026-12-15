-- ShopMenu: the SHOP screen (#22). Tabs: PASSES (gamepasses), GEMS and PACKS (developer products), GOLD
-- (Config.GoldShop: materials for Gold, #50) and BANNER (a preview of the banner that is on now; opens
-- SUMMON). Buying with Robux opens Roblox's purchase prompt;
-- the server grants products in ProcessReceipt (ServerScriptService.Shop) and sets Pass_<Key> attributes
-- for gamepasses. Items whose Id is still 0 show "SOON". Players with paid random items restricted
-- (PaidRandomRestricted attribute) don't see Gems, since Gems buy summons.

local MarketplaceService = game:GetService("MarketplaceService")
local MenuKit = require(script.Parent:WaitForChild("MenuKit"))

local ShopMenu = {}

function ShopMenu.init(ui)
	local Config, player, Remote = ui.Config, ui.player, ui.Remote
	local make, label, pixelButton, setButtonColor, fmt = ui.make, ui.label, ui.pixelButton, ui.setButtonColor, ui.fmt
	local C = ui.colors
	local M = Config.Monetization
	local screen = MenuKit.screen(ui, "SHOP", 820, 560, { icon = "Bag" })
	local profile = nil
	local tab = "Passes"
	local openSummon = nil -- set by ClientMain (api.setSummonOpener); called with a banner id

	local tabs = make("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 }, screen.content)
	local list = make("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -54), BackgroundColor3 = C.rgb(20, 24, 40), BorderSizePixel = 0,
		ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	}, screen.content)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(240, 150), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	make("UIPadding", { PaddingTop = UDim.new(0, 14), PaddingLeft = UDim.new(0, 12), PaddingBottom = UDim.new(0, 10) }, list)
	-- the BANNER tab's page (takes the list's place)
	local bannerPage = make("Frame", {
		Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -54), BackgroundColor3 = C.rgb(20, 24, 40), BorderSizePixel = 0, Visible = false,
	}, screen.content)

	local refresh -- defined below

	-- the Gem pack that gives the most Gems per Robux gets a BEST VALUE ribbon
	local bestValue, bestRatio = nil, 0
	for _, key in ipairs(M.ProductOrder) do
		local product = M.Products[key]
		if product.Gems and not product.Items and product.Robux > 0 and product.Gems / product.Robux > bestRatio then
			bestValue, bestRatio = key, product.Gems / product.Robux
		end
	end

	-- one card. info = { Title, Desc, Robux, State = "buy" | "owned" | "soon", Icon, Ribbon, RibbonColor, Featured, OnBuy }
	local function card(order, info)
		local f = make("Frame", { LayoutOrder = order, BackgroundColor3 = info.Featured and C.rgb(84, 68, 40) or C.PANEL_LIGHT, BorderSizePixel = 0 }, list)
		make("UIStroke", { Color = info.Featured and C.GOLD or C.PANEL_EDGE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
		local icon = MenuKit.icon(info.Icon, 4)
		icon.Position = UDim2.fromOffset(10, 10)
		icon.Parent = f
		local t = label(f, { Position = UDim2.fromOffset(54, 10), Size = UDim2.new(1, -62, 0, 32), Text = string.upper(info.Title), TextScaled = true, TextColor3 = C.GOLD, TextXAlignment = Enum.TextXAlignment.Left })
		make("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 8 }, t)
		local d = label(f, { Position = UDim2.fromOffset(10, 50), Size = UDim2.new(1, -20, 0, 42), Text = info.Desc, TextScaled = true, TextWrapped = true, TextColor3 = C.TEXT_DIM })
		make("UITextSizeConstraint", { MaxTextSize = 14, MinTextSize = 8 }, d)
		if info.Ribbon then
			-- a small tag that sits on the card's top edge
			local ribbon = label(f, {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, -9), Size = UDim2.fromOffset(104, 18),
				BackgroundTransparency = 0, BackgroundColor3 = info.RibbonColor or C.RED_BTN, BorderSizePixel = 0,
				Text = info.Ribbon, TextSize = 11, ZIndex = 3,
			})
			make("UIStroke", { Color = C.PANEL_EDGE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ribbon)
		end
		local state = info.State
		-- state "poor" = a Gold offer the player can't afford yet (grey, but it still says why when pressed)
		local text = state == "owned" and "OWNED" or (state == "soon" and "SOON" or (info.Price or ("R$ " .. fmt(info.Robux))))
		local b = pixelButton(f, text, UDim2.new(1, -24, 0, 40), UDim2.new(0.5, 0, 1, -30), 20,
			state == "buy" and C.GREEN_BTN or C.GREY_BTN, state == "buy" and C.GREEN_EDGE or nil, C.WHITE)
		if state == "poor" then b.MouseButton1Click:Connect(function() screen.say("Not enough Gold: sell units or scrap artifacts", C.RED) end) end
		if state == "buy" then b.MouseButton1Click:Connect(info.OnBuy) end
	end

	-- what a product gives, as one line
	local function contents(product)
		local parts = {}
		if (product.Gems or 0) > 0 then table.insert(parts, fmt(product.Gems) .. " Gems") end
		for _, key in ipairs(Config.MaterialOrder) do
			local n = product.Items and product.Items[key]
			if n then table.insert(parts, ("%d %s"):format(n, Config.Materials[key].Name)) end
		end
		if product.Unit then table.insert(parts, "1 " .. product.Unit .. " unit") end
		return table.concat(parts, ", ")
	end

	-- a product's icon: a bag for bundles, a gem for Gem packs, else its first item
	local function productIcon(product)
		if product.Gems and product.Items then return "Bag" end
		if product.Gems then return "Gem" end
		for _, key in ipairs(Config.MaterialOrder) do
			if product.Items and product.Items[key] then return key end
		end
		return "Bag"
	end

	-- ===== BANNER tab: the banner that is on now =====
	local function showBanner()
		bannerPage:ClearAllChildren()
		local now = math.floor(workspace:GetServerTimeNow())
		local bannerId = nil
		for _, id in ipairs(Config.BannerOrder) do
			if Config.BannerActive(id, now) then
				bannerId = id
				break
			end
		end
		local banner = bannerId and Config.Banners[bannerId]
		if not banner then
			label(bannerPage, { Size = UDim2.fromScale(1, 1), TextSize = 18, TextColor3 = C.TEXT_DIM, Text = "NO BANNER IS OPEN RIGHT NOW" })
			return
		end
		local color = banner.Color or C.GOLD
		local art = make("Frame", {
			Position = UDim2.fromOffset(14, 14), Size = UDim2.new(1, -28, 0, 240), BackgroundColor3 = color:Lerp(C.BLACK, 0.55), BorderSizePixel = 0, ClipsDescendants = true,
		}, bannerPage)
		make("UIStroke", { Color = color, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, art)
		label(art, { Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 34), Text = string.upper(banner.Name), TextSize = 28, TextXAlignment = Enum.TextXAlignment.Left })
		local ends = "ALWAYS AVAILABLE"
		if banner.EndsAt then
			local left = math.max(0, banner.EndsAt - now)
			ends = left >= 86400 and ("ENDS IN %dD %dH"):format(left // 86400, (left % 86400) // 3600)
				or ("ENDS IN %dH %dM"):format(left // 3600, (left % 3600) // 60)
		end
		label(art, { Position = UDim2.fromOffset(16, 44), Size = UDim2.new(1, -32, 0, 22), Text = ends, TextSize = 16, TextColor3 = C.GOLD, TextXAlignment = Enum.TextXAlignment.Left })

		-- the featured unit (rarest), or the rarest units that can drop
		local featuredName, featuredRarity = nil, nil
		for rarity, name in pairs(banner.Featured or {}) do
			if Config.Units[name] and (not featuredRarity or Config.Rarities[rarity].Order > Config.Rarities[featuredRarity].Order) then
				featuredName, featuredRarity = name, rarity
			end
		end
		if featuredName then
			MenuKit.sprite(ui, art, featuredName, UDim2.new(0, 150, 0, 156), { height = 130 })
			label(art, { Position = UDim2.fromOffset(300, 100), Size = UDim2.new(1, -316, 0, 26), Text = "RATE UP", TextSize = 18, TextColor3 = C.GOLD, TextXAlignment = Enum.TextXAlignment.Left })
			local name = label(art, { Position = UDim2.fromOffset(300, 128), Size = UDim2.new(1, -316, 0, 40), Text = string.upper(Config.DisplayName(featuredName)), TextScaled = true, TextColor3 = Config.Rarities[featuredRarity].Color, TextXAlignment = Enum.TextXAlignment.Left })
			make("UITextSizeConstraint", { MaxTextSize = 30 }, name)
			label(art, { Position = UDim2.fromOffset(300, 170), Size = UDim2.new(1, -316, 0, 22), Text = string.upper(featuredRarity), TextSize = 15, TextColor3 = C.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left })
		else
			local shown = {}
			for _, rates in ipairs(Config.BannerRates(bannerId)) do -- rarest first
				for _, u in ipairs(rates.Units) do
					if #shown < 5 then table.insert(shown, u.Name) end
				end
			end
			for i, name in ipairs(shown) do
				MenuKit.sprite(ui, art, name, UDim2.new((i - 0.5) / #shown, 0, 0, 156), { height = 96 })
			end
		end

		local vip = player:GetAttribute("Pass_VIP") == true
		label(bannerPage, {
			Position = UDim2.fromOffset(14, 266), Size = UDim2.new(1, -28, 0, 24), TextSize = 16, TextColor3 = C.TEXT_DIM,
			Text = ("x1  %s GEMS      x10  %s GEMS"):format(fmt(Config.SummonCost(bannerId, 1, vip)), fmt(Config.SummonCost(bannerId, 10, vip))),
		})
		local b = pixelButton(bannerPage, "OPEN SUMMON", UDim2.fromOffset(320, 60), UDim2.new(0.5, 0, 0, 334), 24, C.GREEN_BTN, C.GREEN_EDGE, C.WHITE)
		b.MouseButton1Click:Connect(function()
			screen.close()
			if openSummon then openSummon(bannerId) end
		end)
	end

	local function showTab()
		screen.clear(list)
		list.Visible = tab ~= "Banner"
		bannerPage.Visible = tab == "Banner"
		if tab == "Passes" then
			for i, key in ipairs(M.PassOrder) do
				local pass = M.Passes[key]
				card(i, {
					Title = pass.Name, Desc = pass.Desc, Robux = pass.Robux, Icon = "Crown",
					State = player:GetAttribute("Pass_" .. key) and "owned" or (pass.Id == 0 and "soon" or "buy"),
					OnBuy = function() MarketplaceService:PromptGamePassPurchase(player, pass.Id) end,
				})
			end
		elseif tab == "Banner" then
			showBanner()
		elseif tab == "Gold" then
			-- materials for Gold (the server checks and charges: BuyWithGold)
			local gold = profile and profile.Gold or 0
			for i, key in ipairs(Config.GoldShopOrder) do
				local offer = Config.GoldShop[key]
				card(i, {
					Title = offer.Name, Desc = contents(offer), Icon = productIcon(offer), Price = fmt(offer.Gold) .. " GOLD",
					State = gold >= offer.Gold and "buy" or "poor",
					OnBuy = function()
						local ok, result = screen.call(Remote.BuyWithGold, key)
						if ok and typeof(result) == "table" then
							screen.say("Bought " .. offer.Name, C.GREEN)
							screen.floatText("+" .. contents(result.Rewards), Config.GoldColor)
						end
					end,
				})
			end
		else
			local gems = tab == "Gems"
			if gems and player:GetAttribute("PaidRandomRestricted") then
				label(list, { TextWrapped = true, TextSize = 16, TextColor3 = C.TEXT_DIM, Text = "Gems can't be bought with Robux in your region." })
				return
			end
			local order = 0
			for _, key in ipairs(M.ProductOrder) do
				local product = M.Products[key]
				-- GEMS: plain Gem packs; PACKS: everything with items (Starter Pack, Trait Stones...).
				-- A one-time pack that was bought stays (as OWNED); one whose offer ran out is hidden.
				local bought = product.OneTime and profile and profile.Flags and profile.Flags[key]
				local offered = bought or Config.ProductOffered(key, profile, math.floor(workspace:GetServerTimeNow()))
				if (product.Items == nil) == gems and offered then
					order += 1
					card(order, {
						Title = product.Name, Desc = contents(product), Robux = product.Robux, Icon = productIcon(product),
						State = bought and "owned" or (product.Id == 0 and "soon" or "buy"),
						Ribbon = (product.OneTime and "ONE TIME") or (key == bestValue and "BEST VALUE") or nil,
						RibbonColor = product.OneTime and C.rgb(150, 100, 255) or C.RED_BTN,
						Featured = product.OneTime or key == bestValue,
						OnBuy = function() MarketplaceService:PromptProductPurchase(player, product.Id) end,
					})
				end
			end
		end
	end

	local tabButtons = {}
	for i, name in ipairs({ "Passes", "Gems", "Packs", "Gold", "Banner" }) do
		local b = pixelButton(tabs, string.upper(name), UDim2.fromOffset(148, 40), UDim2.new(0, 74 + (i - 1) * 158, 0, 22), 17)
		tabButtons[name] = b
		b.MouseButton1Click:Connect(function()
			tab = name
			refresh()
		end)
	end

	refresh = function()
		for name, b in pairs(tabButtons) do setButtonColor(b, name == tab and C.GREEN_BTN or C.BTN) end
		showTab()
	end
	-- a pass bought during this session shows as OWNED at once
	player.AttributeChanged:Connect(function(attr)
		if screen.isOpen() and (attr:sub(1, 5) == "Pass_" or attr == "PaidRandomRestricted") then refresh() end
	end)

	local api = {}
	function api.open(whichTab)
		tab = whichTab or tab
		screen.open()
		refresh()
	end
	function api.close() screen.close() end
	function api.setProfile(p)
		profile = p
		screen.setProfile(p)
		if screen.isOpen() then refresh() end
	end
	function api.setSummonOpener(fn) openSummon = fn end
	-- The Starter Pack offer (#27): opens the PACKS tab once per session for a player who has cleared a
	-- stage, hasn't bought it, and is still inside its OfferDays. Returns true when it opened.
	local offeredThisSession = false
	function api.offerStarter()
		local product = M.Products.StarterPack
		if offeredThisSession or not profile or not product or product.Id == 0 then return false end
		if (profile.Stats and profile.Stats.StagesCleared or 0) < 1 then return false end
		if not Config.ProductOffered("StarterPack", profile, math.floor(workspace:GetServerTimeNow())) then return false end
		offeredThisSession = true
		api.open("Packs")
		screen.say("STARTER PACK: a one-time offer for new players!", C.GOLD)
		return true
	end
	return api
end

return ShopMenu
