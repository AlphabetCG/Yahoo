-- IndexMenu: the INDEX screen, everything the player has ever owned (profile.Index, Config.Index). Tabs:
--   CHARACTERS  every normal unit (a reward per unit and per 5 units), with a details panel
--   SPECIAL     Secret and Limited units, with their own reward
--   ARTIFACTS   every rarity x stat, with a reward per complete rarity
-- CLAIM takes every reward that is ready, on all tabs (ClaimIndex). Units never owned are silhouettes;
-- units nobody can get (Unobtainable) are only listed for players who own one.

local MenuKit = require(script.Parent:WaitForChild("MenuKit"))

local IndexMenu = {}

function IndexMenu.init(ui)
	local Config, Remote = ui.Config, ui.Remote
	local make, label, pixelButton, setButtonColor = ui.make, ui.label, ui.pixelButton, ui.setButtonColor
	local C = ui.colors
	local I, A = Config.Index, Config.Artifacts
	local screen = MenuKit.screen(ui, "INDEX", 900, 600, { icon = "Book", accent = C.rgb(80, 170, 220) })
	local EMPTY = { Units = {}, Artifacts = {}, Claimed = {} }
	local DARK = C.rgb(10, 12, 20) -- silhouettes
	local STAT_ICONS = { Damage = "Sword", Range = "Target", Speed = "Bolt", Money = "Gold" } -- same as ArtifactMenu
	local TABS = { "CHARACTERS", "SPECIAL", "ARTIFACTS" }
	local index = EMPTY
	local tab = "CHARACTERS"
	local selected = nil -- the unit in the details panel
	local refresh -- defined below

	-- a rarity's colour as text on a dark panel (Secret's own colour is nearly black)
	local function rarityColor(rarity)
		return rarity == "Secret" and C.WHITE or Config.Rarities[rarity].Color
	end

	-- a label whose text shrinks to fit, up to `maxSize`
	local function fitLabel(parent, maxSize, props)
		props.TextScaled = true
		local t = label(parent, props)
		make("UITextSizeConstraint", { MaxTextSize = maxSize, MinTextSize = 6 }, t)
		return t
	end

	local tabButtons = {}
	for i, name in ipairs(TABS) do
		local b = pixelButton(screen.content, name, UDim2.fromOffset(170, 40), UDim2.fromOffset(88 + (i - 1) * 184, 22), 18)
		b.MouseButton1Click:Connect(function()
			tab = name
			selected = nil
			screen.say("")
			refresh()
		end)
		tabButtons[name] = b
	end
	local claimButton = pixelButton(screen.content, "CLAIM", UDim2.fromOffset(200, 44), UDim2.new(1, -104, 0, 22), 20)
	local progress = fitLabel(screen.content, 16, {
		Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 24), TextColor3 = C.GOLD, TextXAlignment = Enum.TextXAlignment.Left, Text = "",
	})

	-- units: cards on the left, details on the right
	local unitPage = make("Frame", { Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 1, -80), BackgroundTransparency = 1 }, screen.content)
	local grid = make("ScrollingFrame", {
		Size = UDim2.new(0, 580, 1, 0), BackgroundColor3 = C.rgb(20, 24, 40), BorderSizePixel = 0,
		ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	}, unitPage)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(130, 146), CellPadding = UDim2.fromOffset(9, 9), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, grid)
	local details = make("Frame", { Position = UDim2.fromOffset(590, 0), Size = UDim2.new(1, -590, 1, 0), BackgroundColor3 = C.rgb(20, 24, 40), BorderSizePixel = 0 }, unitPage)

	local artifactPage = make("Frame", { Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 1, -80), BackgroundTransparency = 1 }, screen.content)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, artifactPage)

	-- where a unit can be got right now
	local function sourceOf(name)
		local sources = {}
		local now = workspace:GetServerTimeNow()
		for _, id in ipairs(Config.BannerOrder) do
			if Config.BannerActive(id, now) then
				for _, row in ipairs(Config.BannerRates(id)) do
					for _, u in ipairs(row.Units) do
						if u.Name == name then table.insert(sources, Config.Banners[id].Name) end
					end
				end
			end
		end
		for _, stage in pairs(Config.Stages) do
			if stage.UnitDrops and stage.UnitDrops[name] then
				local map = Config.Maps[stage.Map]
				table.insert(sources, ("%s %s"):format(map and map.Name or stage.Map, stage.Name))
			end
		end
		table.sort(sources)
		return #sources > 0 and table.concat(sources, ", ") or "Not available right now"
	end

	local function showDetails()
		details:ClearAllChildren()
		local name = selected
		if not name then
			label(details, { Size = UDim2.fromScale(1, 1), Text = "SELECT A\nCHARACTER", TextSize = 18, TextColor3 = C.TEXT_DIM })
			return
		end
		local unit = Config.Units[name]
		local known = index.Units[name] ~= nil
		MenuKit.sprite(ui, details, name, UDim2.new(0.5, 0, 0, 54), { height = 88, silhouette = not known and DARK or nil })
		local y = 104
		local function line(h, text, size, color)
			fitLabel(details, size, { Position = UDim2.fromOffset(8, y), Size = UDim2.new(1, -16, 0, h), Text = text, TextWrapped = true, TextColor3 = color })
			y += h
		end
		line(24, known and Config.DisplayName(name) or "???", 20, C.WHITE)
		line(20, string.upper(unit.Rarity) .. (unit.Limited and "  LIMITED" or ""), 14, rarityColor(unit.Rarity))
		if known then
			local role, roleColor = Config.RoleOf(name)
			line(22, role, 14, roleColor)
			for level, stats in ipairs(unit.Levels) do
				local text = ("%d. %s"):format(level, Config.UnitSummary(name, stats))
				if not Config.UnitType(name) then text ..= ("  SPA %s"):format(tostring(stats.Cooldown)) end
				line(18, text, 12, C.WHITE)
				local ability = Config.DescribeAbility(stats.Ability)
				if ability then line(14, ability, 11, C.GOLD) end
			end
		else
			line(40, "Get this character to see its stats.", 14, C.TEXT_DIM)
		end
		y += 4
		if not unit.Unobtainable then line(40, "FROM: " .. sourceOf(name), 13, C.TEXT_DIM) end
	end

	-- draws the unit cards; returns how many there are
	local function buildUnits(special)
		screen.clear(grid)
		local list = {}
		for order, name in ipairs(Config.UnitOrder) do
			if Config.IsSpecialUnit(name) == special and (index.Units[name] or not Config.Units[name].Unobtainable) then
				table.insert(list, { Name = name, Order = order, Rarity = Config.RarityOf(name).Order })
			end
		end
		table.sort(list, function(a, b)
			if a.Rarity ~= b.Rarity then return a.Rarity < b.Rarity end
			return a.Order < b.Order
		end)
		local reward = special and I.SpecialReward or I.UnitReward
		for i, entry in ipairs(list) do
			local name = entry.Name
			local known = index.Units[name] ~= nil
			local color = rarityColor(Config.Units[name].Rarity)
			local card = make("TextButton", {
				LayoutOrder = i, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
				BackgroundColor3 = name == selected and C.rgb(70, 84, 128) or (known and C.PANEL_LIGHT or C.PANEL),
			}, grid)
			make("UIStroke", { Color = name == selected and C.WHITE or color, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
			MenuKit.sprite(ui, card, name, UDim2.new(0.5, 0, 0, 46), { height = 70, silhouette = not known and DARK or nil })
			fitLabel(card, 15, { Position = UDim2.fromOffset(4, 86), Size = UDim2.new(1, -8, 0, 20), Text = known and Config.DisplayName(name) or "???" })
			label(card, { Position = UDim2.fromOffset(0, 106), Size = UDim2.new(1, 0, 0, 14), Text = string.upper(Config.Units[name].Rarity), TextSize = 11, TextColor3 = color })
			if index.Claimed["unit:" .. name] then
				local check = MenuKit.icon("Check", 2)
				check.AnchorPoint = Vector2.new(0.5, 0)
				check.Position = UDim2.new(0.5, 0, 0, 124)
				check.Parent = card
			else
				fitLabel(card, 13, { -- one line per part of the reward
					Position = UDim2.fromOffset(4, 119), Size = UDim2.new(1, -8, 0, 25),
					Text = (MenuKit.rewardText(ui, reward):gsub("  ", "\n")), TextColor3 = known and C.GOLD or C.TEXT_DIM,
				})
			end
			card.MouseButton1Click:Connect(function()
				selected = name
				refresh()
			end)
		end
		showDetails()
		return #list
	end

	local function buildArtifacts()
		screen.clear(artifactPage)
		local totalWeight, rates = 0, {}
		for _, rarity in ipairs(A.RarityOrder) do totalWeight += A.Rarities[rarity].Weight end
		for i, rarity in ipairs(A.RarityOrder) do
			local def = A.Rarities[rarity]
			table.insert(rates, ("%s %d%%"):format(string.upper(rarity), math.floor(def.Weight / totalWeight * 100 + 0.5)))
			local count = Config.ArtifactSetCount(index, rarity)
			local complete = count >= #A.StatOrder
			local claimed = index.Claimed["set:" .. rarity]
			local row = make("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 76), BackgroundTransparency = 1 }, artifactPage)
			label(row, {
				Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(196, 22), TextSize = 17, TextColor3 = def.Color, TextXAlignment = Enum.TextXAlignment.Left,
				Text = ("%s  %d/%d"):format(string.upper(rarity), count, #A.StatOrder),
			})
			fitLabel(row, 13, {
				Position = UDim2.fromOffset(0, 32), Size = UDim2.fromOffset(190, 34), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
				Text = claimed and "CLAIMED" or MenuKit.rewardText(ui, I.ArtifactSets[rarity] or {}),
				TextColor3 = claimed and C.GREEN or (complete and C.GOLD or C.TEXT_DIM),
			})
			for n, stat in ipairs(A.StatOrder) do
				local known = index.Artifacts[Config.ArtifactKey(rarity, stat)] ~= nil
				local cell = make("Frame", {
					Position = UDim2.fromOffset(204 + (n - 1) * 164, 2), Size = UDim2.fromOffset(154, 72), BorderSizePixel = 0,
					BackgroundColor3 = known and C.PANEL_LIGHT or C.PANEL,
				}, row)
				make("UIStroke", { Color = known and def.Color or C.PANEL_EDGE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, cell)
				if known then
					local icon = MenuKit.icon(STAT_ICONS[stat] or "Ring", 4, def.Color)
					icon.AnchorPoint = Vector2.new(0.5, 0)
					icon.Position = UDim2.new(0.5, 0, 0, 8)
					icon.Parent = cell
				end
				label(cell, {
					Position = UDim2.fromOffset(0, known and 46 or 0), Size = known and UDim2.new(1, 0, 0, 20) or UDim2.fromScale(1, 1),
					Text = known and Config.DescribeMods({ [stat] = A.Stats[stat].Base * def.Mult }) or "???", TextSize = 14, TextColor3 = known and C.WHITE or C.TEXT_DIM,
				})
			end
		end
		label(artifactPage, {
			LayoutOrder = 99, Size = UDim2.new(1, 0, 0, 18), TextSize = 12, TextColor3 = C.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left,
			Text = ("DROPS: BOSS KILL %d%%, STAGE CLEAR %d%%   -   %s"):format(
				math.floor(A.Drops.Boss * 100 + 0.5), math.floor(A.Drops.Clear * 100 + 0.5), table.concat(rates, ", ")),
		})
	end

	refresh = function()
		for name, b in pairs(tabButtons) do setButtonColor(b, name == tab and C.BTN or C.GREY_BTN) end
		unitPage.Visible, artifactPage.Visible = tab ~= "ARTIFACTS", tab == "ARTIFACTS"
		local ready = #Config.IndexClaimable(index)
		claimButton.Text = ready > 0 and ("CLAIM (%d)"):format(ready) or "CLAIM"
		setButtonColor(claimButton, ready > 0 and C.GREEN_BTN or C.GREY_BTN)

		local normal, special = Config.IndexCounts(index)
		if tab == "CHARACTERS" then
			local total = buildUnits(false)
			-- the first milestone not claimed yet: ready, or still to reach
			local milestone = I.MilestoneEvery
			while index.Claimed["milestone:" .. milestone] do milestone += I.MilestoneEvery end
			progress.Text = ("%d / %d DISCOVERED"):format(normal, total)
			if milestone <= total then
				progress.Text ..= ("   -   %s %d: %s"):format(normal >= milestone and "READY FOR" or "AT", milestone, MenuKit.rewardText(ui, I.MilestoneReward))
			end
		elseif tab == "SPECIAL" then
			local total = buildUnits(true)
			progress.Text = ("%d / %d SECRET AND LIMITED DISCOVERED"):format(special, total)
		else
			local found = 0
			for _, rarity in ipairs(A.RarityOrder) do found += Config.ArtifactSetCount(index, rarity) end
			progress.Text = ("%d / %d DISCOVERED   -   COMPLETE A RARITY FOR ITS REWARD"):format(found, #A.RarityOrder * #A.StatOrder)
			buildArtifacts()
		end
	end

	claimButton.MouseButton1Click:Connect(function()
		if #Config.IndexClaimable(index) == 0 then return end
		local ok, result = screen.call(Remote.ClaimIndex)
		if ok and typeof(result) == "table" then
			screen.say(("Claimed %d reward%s!"):format(result.Count, result.Count == 1 and "" or "s"), C.GREEN)
			screen.floatText(MenuKit.rewardText(ui, result.Rewards), C.GOLD)
		end
	end)

	local api = {}
	function api.open()
		screen.open()
		refresh()
	end
	function api.close() screen.close() end
	function api.setProfile(p)
		index = p and p.Index or EMPTY
		screen.setProfile(p)
		if screen.isOpen() then refresh() end
	end
	-- is any reward waiting? (the "!" on the main menu's INDEX button)
	function api.isClaimable()
		return #Config.IndexClaimable(index) > 0
	end
	return api
end

return IndexMenu
