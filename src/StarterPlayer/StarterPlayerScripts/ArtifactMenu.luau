-- ArtifactMenu: the ARTIFACTS screen (#21). Lists the player's artifacts (rarity + one stat, see
-- Config.Artifacts; the icon shows the stat, in the rarity's colour), who wears each one, and lets them
-- put an artifact on a unit copy, take it off, or scrap it for Gold (SCRAP needs a second press).
-- Artifacts drop at the end of stages. The server does every change (EquipArtifact, ScrapArtifact).

local MenuKit = require(script.Parent:WaitForChild("MenuKit"))

local ArtifactMenu = {}

function ArtifactMenu.init(ui)
	local Config, Remote = ui.Config, ui.Remote
	local make, label, pixelButton, setButtonColor = ui.make, ui.label, ui.pixelButton, ui.setButtonColor
	local C = ui.colors
	local A = Config.Artifacts
	local screen = MenuKit.screen(ui, "ARTIFACTS", 820, 560, { icon = "Ring" })
	local profile = nil
	local selectedId = nil
	local confirmUntil = 0 -- SCRAP: a second press before this time scraps the artifact
	local STAT_ICONS = { Damage = "Sword", Range = "Target", Speed = "Bolt", Money = "Gold" } -- MenuKit.icon names

	local function statText(artifact)
		return string.upper(artifact.Rarity) .. "  " .. Config.DescribeMods({ [artifact.Stat] = artifact.Value })
	end

	local function wearerOf(id)
		for _, u in pairs(profile and profile.Units or {}) do
			if u.Artifact == id then return u end
		end
		return nil
	end

	local function scrollList(position, size)
		local s = make("ScrollingFrame", {
			Position = position, Size = size, BackgroundColor3 = C.LIST_BACK, BorderSizePixel = 0,
			ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
		}, screen.content)
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, s)
		make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 14), PaddingBottom = UDim.new(0, 6) }, s)
		return s
	end

	-- left: every artifact; right: the chosen one, its buttons, and the units it can go on
	local countLabel = label(screen.content, { Size = UDim2.fromOffset(340, 22), TextSize = 16, TextColor3 = C.GOLD, TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
	local bag = scrollList(UDim2.fromOffset(0, 26), UDim2.fromOffset(340, 414))
	local info = label(screen.content, { Position = UDim2.fromOffset(356, 0), Size = UDim2.fromOffset(424, 26), TextScaled = true, Text = "SELECT AN ARTIFACT", TextColor3 = C.TEXT_DIM })
	make("UITextSizeConstraint", { MaxTextSize = 20 }, info)
	local wornLabel = label(screen.content, { Position = UDim2.fromOffset(356, 28), Size = UDim2.fromOffset(424, 20), TextSize = 15, TextColor3 = C.TEXT_DIM, Text = "" })
	local unequipButton = pixelButton(screen.content, "TAKE OFF", UDim2.fromOffset(200, 44), UDim2.new(0, 460, 0, 74), 17, "nav")
	local scrapButton = pixelButton(screen.content, "SCRAP", UDim2.fromOffset(200, 44), UDim2.new(0, 676, 0, 74), 17, "danger")
	local unitTitle = label(screen.content, { Position = UDim2.fromOffset(356, 102), Size = UDim2.fromOffset(424, 20), TextSize = 15, TextColor3 = C.GOLD, TextXAlignment = Enum.TextXAlignment.Left, Text = "PUT IT ON A UNIT", Visible = false })
	local unitList = scrollList(UDim2.fromOffset(356, 126), UDim2.fromOffset(424, 314))

	local refresh -- defined below

	unequipButton.MouseButton1Click:Connect(function()
		if selectedId and screen.call(Remote.EquipArtifact, selectedId, "") then screen.say("Taken off", C.GREEN) end
	end)
	scrapButton.MouseButton1Click:Connect(function()
		local artifact = profile and selectedId and profile.Artifacts[selectedId]
		if not artifact then return end
		if wearerOf(selectedId) then
			screen.say("Take it off the unit first", C.RED)
			return
		end
		-- scrapping can't be undone: ask for a second press
		if os.clock() > confirmUntil then
			confirmUntil = os.clock() + 3
			scrapButton.Text = "PRESS AGAIN"
			screen.say("Scrapping destroys the artifact. Press SCRAP again to confirm.", C.GOLD)
			task.delay(3.1, function() -- too late: the button goes back to "SCRAP +NG"
				if screen.isOpen() then refresh() end
			end)
			return
		end
		confirmUntil = 0
		local ok, gold = screen.call(Remote.ScrapArtifact, selectedId)
		if ok then
			selectedId = nil
			screen.say(("Scrapped for %d Gold"):format(gold or 0), Config.GoldColor)
			screen.floatText(("+%d GOLD"):format(gold or 0), Config.GoldColor)
		end
	end)

	refresh = function()
		screen.clear(bag)
		screen.clear(unitList)
		local artifacts = {}
		for _, a in pairs(profile and profile.Artifacts or {}) do table.insert(artifacts, a) end
		table.sort(artifacts, function(x, y)
			local rx, ry = table.find(A.RarityOrder, x.Rarity) or 0, table.find(A.RarityOrder, y.Rarity) or 0
			if rx ~= ry then return rx > ry end
			if x.Value ~= y.Value then return x.Value > y.Value end
			return x.Id < y.Id
		end)
		countLabel.Text = ("ARTIFACTS  %d/%d"):format(#artifacts, A.MaxOwned)
		if selectedId and not (profile and profile.Artifacts[selectedId]) then selectedId = nil end
		if #artifacts == 0 then
			label(bag, { Size = UDim2.new(1, 0, 0, 80), TextWrapped = true, TextSize = 15, TextColor3 = C.TEXT_DIM,
				Text = "No artifacts yet.\nThey drop when you clear a stage\nor kill the boss." })
		end
		for i, a in ipairs(artifacts) do
			local color = A.Rarities[a.Rarity].Color
			local row = make("TextButton", {
				LayoutOrder = i, Size = UDim2.new(1, 0, 0, 44), Text = "", AutoButtonColor = false,
				BackgroundColor3 = a.Id == selectedId and C.CARD_SELECTED or C.CARD, BorderSizePixel = 0,
			}, bag)
			make("UIStroke", { Color = a.Id == selectedId and C.WHITE or color, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, row)
			-- the artifact's icon in a slot at the left end
			local iconSlot = ui.slot(row, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(32, 32) })
			iconSlot:FindFirstChildOfClass("UIStroke").Color = color
			local icon = MenuKit.icon(STAT_ICONS[a.Stat] or "Ring", 3, color)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			icon.Parent = iconSlot
			label(row, { Position = UDim2.fromOffset(44, 2), Size = UDim2.new(1, -50, 0, 22), Text = statText(a), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color })
			local wearer = wearerOf(a.Id)
			label(row, { Position = UDim2.fromOffset(44, 22), Size = UDim2.new(1, -50, 0, 18), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT_DIM,
				Text = wearer and ("ON %s LV%d"):format(Config.DisplayName(wearer.Name), wearer.Level) or "IN THE BAG" })
			row.MouseButton1Click:Connect(function()
				selectedId = a.Id
				confirmUntil = 0
				screen.say("")
				refresh()
			end)
		end

		local artifact = profile and selectedId and profile.Artifacts[selectedId]
		unequipButton.Visible, scrapButton.Visible = artifact ~= nil, artifact ~= nil
		unitTitle.Visible, unitList.Visible = artifact ~= nil, artifact ~= nil -- nothing chosen: the right side stays empty
		if not artifact then
			info.Text, info.TextColor3 = "SELECT AN ARTIFACT", C.TEXT_DIM
			wornLabel.Text = ""
			return
		end
		info.Text, info.TextColor3 = statText(artifact), A.Rarities[artifact.Rarity].Color
		local wearer = wearerOf(artifact.Id)
		wornLabel.Text = wearer and ("WORN BY %s LV%d"):format(Config.DisplayName(wearer.Name), wearer.Level) or "NOT WORN"
		setButtonColor(unequipButton, wearer and "nav" or "disabled")
		if os.clock() > confirmUntil then scrapButton.Text = ("SCRAP  +%dG"):format(A.Rarities[artifact.Rarity].ScrapGold) end
		setButtonColor(scrapButton, wearer and "disabled" or "danger")

		-- units, best first: EQUIP puts this artifact on that copy (replacing what it wore)
		local units = {}
		for _, u in pairs(profile.Units) do
			if Config.Units[u.Name] then table.insert(units, u) end
		end
		table.sort(units, function(x, y)
			local rx, ry = Config.RarityOf(x.Name).Order, Config.RarityOf(y.Name).Order
			if rx ~= ry then return rx > ry end
			if x.Level ~= y.Level then return x.Level > y.Level end
			return x.Id < y.Id
		end)
		for i, u in ipairs(units) do
			local row = make("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = C.CARD, BorderSizePixel = 0 }, unitList)
			MenuKit.sprite(ui, row, u.Name, UDim2.fromOffset(24, 20), { height = 32 })
			label(row, { Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -168, 0, 22), Text = ("%s  LV%d"):format(Config.DisplayName(u.Name), u.Level), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Config.RarityOf(u.Name).Color })
			local current = u.Artifact and profile.Artifacts[u.Artifact]
			label(row, { Position = UDim2.fromOffset(48, 20), Size = UDim2.new(1, -168, 0, 18), TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TEXT_DIM,
				Text = current and ("WEARS " .. statText(current)) or "NO ARTIFACT" })
			local isWearer = u.Artifact == artifact.Id
			local b = pixelButton(row, isWearer and "WORN" or "EQUIP", UDim2.fromOffset(100, 36), UDim2.new(1, -58, 0.5, 0), 15, isWearer and "disabled" or "confirm")
			if not isWearer then
				b.MouseButton1Click:Connect(function()
					if screen.call(Remote.EquipArtifact, artifact.Id, u.Id) then screen.say("Equipped on " .. Config.DisplayName(u.Name), C.GREEN) end
				end)
			end
		end
	end

	local api = {}
	function api.open()
		screen.open()
		refresh()
	end
	function api.close() screen.close() end
	function api.setProfile(p)
		profile = p
		screen.setProfile(p)
		if screen.isOpen() then refresh() end
	end
	return api
end

return ArtifactMenu
