-- InventoryMenu: the INVENTORY screen (main menu), built on MenuKit.screen (#77).
--   UNITS: the loadout (6 slots, keys 1-6), every owned unit as a slot card (sort / filter), and the
--          chosen unit's details: EQUIP / SWAP / UNEQUIP, FEED Wisp Essence, LOCK, SELL (asks again).
--   MATERIALS: what the player owns of each material.
-- Data comes from the server's saved profile; every action goes through a RemoteFunction and the server
-- sends the updated profile back (ClientMain passes it in with api.setProfile).
-- ClientMain passes its UI kit in (ui) plus makePortrait (the unit portrait the HUD shop cards use too).

local MenuKit = require(script.Parent:WaitForChild("MenuKit"))

local InventoryMenu = {}

function InventoryMenu.init(ui, makePortrait)
	local Config, Remote, PixelArt = ui.Config, ui.Remote, ui.PixelArt
	local make, label, pixelButton, setButtonColor, fmt = ui.make, ui.label, ui.pixelButton, ui.setButtonColor, ui.fmt
	local C = ui.colors
	local screen = MenuKit.screen(ui, "INVENTORY", 780, 640, { icon = "Bag" })
	local content = screen.content -- 740 x 524

	local profile = nil

	-- ===== state =====
	local inventoryTab = "Units"
	local SORT_MODES = { "Rarity", "Level", "Newest" }
	local sortMode = "Rarity"
	local filterMode = "All"          -- "All" or a rarity name
	local selectedInvUid = nil        -- unit shown in the detail panel
	local pickingSlotFor = nil        -- unit waiting for the player to pick a loadout slot (loadout full)
	local sellConfirmUntil = 0

	-- the unit copy in loadout slot `slot` (nil when the slot is empty)
	local function slotUnit(slot)
		local uid = profile and profile.Loadout and profile.Loadout[slot]
		return (uid and uid ~= "" and profile.Units[uid]) or nil
	end
	-- the loadout slot a unit copy is in (nil when it isn't equipped)
	local function loadoutSlotOf(uid)
		if not profile or not profile.Loadout then return nil end
		return table.find(profile.Loadout, uid)
	end

	local function fmtNum(v) return (("%.1f"):format(v):gsub("%.0$", "")) end
	local function spaText(v)
		return (("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", "")) .. "s"
	end

	-- small sprite (for loadout slots); fits a box of `boxSize` pixels
	local function miniSprite(parent, name, boxSize)
		local w, h = PixelArt.size(name)
		local scale = math.max(1, math.floor((boxSize - 8) / math.max(w, h)))
		local holder = make("Frame", {
			Position = UDim2.new(0.5, -(w * scale) / 2, 0.5, -(h * scale) / 2),
			Size = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
		}, parent)
		local scaler = make("Frame", { Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }, holder)
		make("UIScale", { Scale = scale }, scaler)
		PixelArt.sprite(name).Parent = scaler
	end

	-- a small tag (equipped slot, LIMITED...): coloured box with a stepped outline
	local function tag(parent, text, color, position, anchor)
		local f = make("Frame", {
			AnchorPoint = anchor or Vector2.zero, Position = position, Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 3,
		}, parent)
		ui.steppedOutline(f, 2, C.PANEL_EDGE)
		make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, f)
		label(f, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18), Text = text, TextSize = 12, ZIndex = 3 })
		return f
	end

	local refreshInventory -- defined below; the buttons call it

	-- ===== top row: tabs, sort, filter =====
	local tabs = ui.tabs(content, { "UNITS", "MATERIALS" }, UDim2.fromOffset(0, 0), UDim2.fromOffset(440, 44), function(i)
		inventoryTab = i == 1 and "Units" or "Materials"
		refreshInventory()
	end, 20)
	local sortButton = pixelButton(content, "SORT: RARITY", UDim2.fromOffset(140, 44), UDim2.new(0, 530, 0, 22), 14, "neutral")
	local filterButton = pixelButton(content, "SHOW: ALL", UDim2.fromOffset(140, 44), UDim2.new(0, 670, 0, 22), 14, "neutral")

	local unitsView = make("Frame", { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -54), BackgroundTransparency = 1 }, content)
	local materialsView = make("Frame", { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -54), BackgroundTransparency = 1, Visible = false }, content)

	-- ===== loadout strip: one slot per loadout place, its key number in the corner =====
	label(unitsView, {
		Size = UDim2.fromOffset(470, 20),
		Text = "LOADOUT  (used in stages, keys 1-" .. Config.LoadoutSlots .. ")",
		TextSize = 15,
		TextColor3 = C.GOLD,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local slotButtons = {}
	for slot = 1, Config.LoadoutSlots do
		local b = make("TextButton", {
			Position = UDim2.fromOffset((slot - 1) * 76, 24),
			Size = UDim2.fromOffset(66, 66),
			BackgroundColor3 = C.SLOT,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
		}, unitsView)
		local stroke = make("UIStroke", { Color = C.SLOT_EDGE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		local slotContent = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, b)
		slotButtons[slot] = { Button = b, Stroke = stroke, Content = slotContent }
	end

	-- ===== unit grid =====
	local unitsScroll = make("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 100),
		Size = UDim2.fromOffset(470, 370),
		BackgroundColor3 = C.LIST_BACK,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
	}, unitsView)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(140, 176), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, unitsScroll)
	make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }, unitsScroll)

	-- ===== detail panel =====
	local detail = make("Frame", {
		Position = UDim2.fromOffset(486, 0),
		Size = UDim2.fromOffset(254, 470),
		BackgroundColor3 = C.CARD,
		BorderSizePixel = 0,
	}, unitsView)
	ui.steppedOutline(detail, 3, C.PANEL_EDGE)
	local detailEmpty = label(detail, {
		Size = UDim2.fromScale(1, 1),
		Text = "SELECT A UNIT",
		TextSize = 20,
		TextColor3 = C.TEXT_DIM,
	})
	local detailContent = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, detail)
	-- header bar with the unit's name
	local dName = select(2, ui.header(detailContent, "", { y = 4, height = 34, textSize = 20 }))
	local detailPortrait = make("Frame", { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 96), BackgroundTransparency = 1 }, detailContent)
	-- one line of text that shrinks to stay inside the panel (long traits and abilities); x = its left edge
	local function detailLine(y, size, color, x)
		return label(detailContent, {
			Position = UDim2.fromOffset(x or 14, y),
			Size = UDim2.new(1, -((x or 14) + 14), 0, size + 4),
			Text = "",
			TextSize = size,
			TextColor3 = color or C.WHITE,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
	end
	local dSub = detailLine(140, 16, C.GOLD)
	-- XP: a stat bar with a star at its left end
	local xpBar = ui.statBar(detailContent, "Star", UDim2.fromOffset(12, 162), UDim2.new(1, -24, 0, 24), C.GEMS)
	-- stat lines, each with a pixel icon in front (hidden when the line is empty)
	local function statLine(y, icon)
		local i = MenuKit.icon(icon, 2)
		i.Position = UDim2.fromOffset(14, y + 2)
		i.Visible = false
		i.Parent = detailContent
		local line = detailLine(y, 15, C.TEXT_DIM, 36)
		line:GetPropertyChangedSignal("Text"):Connect(function() i.Visible = line.Text ~= "" end)
		return line
	end
	local dDamage = statLine(192, "Sword")
	local dRange = statLine(212, "Target")
	local dSpeed = statLine(232, "Bolt")
	local dAbility = detailLine(254, 14, C.GREEN)
	local dState = detailLine(274, 15, C.TEXT_DIM)
	local equipButton = pixelButton(detailContent, "EQUIP", UDim2.new(1, -28, 0, 44), UDim2.new(0.5, 0, 0, 322), 20, "confirm")
	local feed1Button = pixelButton(detailContent, "FEED 1", UDim2.fromOffset(108, 44), UDim2.new(0, 68, 0, 372), 16, "nav")
	local feed10Button = pixelButton(detailContent, "FEED 10", UDim2.fromOffset(108, 44), UDim2.new(1, -68, 0, 372), 16, "nav")
	local dEssence = detailLine(396, 12, C.TEXT_DIM)
	dEssence.TextXAlignment = Enum.TextXAlignment.Center
	local lockButton = pixelButton(detailContent, "LOCK", UDim2.fromOffset(108, 44), UDim2.new(0, 68, 0, 440), 16, "neutral")
	local sellButtonInv = pixelButton(detailContent, "SELL", UDim2.fromOffset(108, 44), UDim2.new(1, -68, 0, 440), 16, "danger")

	-- ===== materials =====
	local materialsScroll = make("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.LIST_BACK,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
	}, materialsView)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, materialsScroll)
	make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 18), PaddingBottom = UDim.new(0, 10) }, materialsScroll)

	-- ===== refresh =====
	local function ownedUnitsSorted()
		local owned = {}
		if profile then
			for _, u in pairs(profile.Units) do
				if Config.Units[u.Name] and (filterMode == "All" or Config.Units[u.Name].Rarity == filterMode) then
					table.insert(owned, u)
				end
			end
		end
		table.sort(owned, function(a, b)
			local ra, rb = Config.RarityOf(a.Name).Order, Config.RarityOf(b.Name).Order
			if sortMode == "Level" and a.Level ~= b.Level then return a.Level > b.Level end
			if sortMode == "Newest" and (a.Obtained or 0) ~= (b.Obtained or 0) then return (a.Obtained or 0) > (b.Obtained or 0) end
			if ra ~= rb then return ra > rb end
			if a.Level ~= b.Level then return a.Level > b.Level end
			if (a.Obtained or 0) ~= (b.Obtained or 0) then return (a.Obtained or 0) > (b.Obtained or 0) end
			return a.Id < b.Id
		end)
		return owned
	end

	local function refreshLoadoutStrip()
		for slot, s in pairs(slotButtons) do
			s.Content:ClearAllChildren()
			local u = slotUnit(slot)
			local picking = pickingSlotFor ~= nil
			s.Stroke.Color = picking and C.GOLD or ((u and u.Id == selectedInvUid) and C.WHITE or (u and Config.RarityOf(u.Name).Color or C.SLOT_EDGE))
			s.Stroke.Thickness = (picking or (u and u.Id == selectedInvUid)) and 4 or 3
			local key = make("Frame", { Position = UDim2.fromOffset(2, 2), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = C.PANEL_EDGE, BorderSizePixel = 0, ZIndex = 3 }, s.Content)
			label(key, { Size = UDim2.fromScale(1, 1), Text = tostring(slot), TextSize = 12, ZIndex = 3 })
			if u then
				miniSprite(s.Content, u.Name, 60)
				label(s.Content, { Position = UDim2.new(0, 0, 1, -15), Size = UDim2.new(1, 0, 0, 14), Text = "LV" .. u.Level, TextSize = 12, TextColor3 = C.GOLD, ZIndex = 3 })
			else
				label(s.Content, { Size = UDim2.fromScale(1, 1), Text = "EMPTY", TextSize = 12, TextColor3 = C.TEXT_DIM })
			end
		end
	end

	-- a unit card: a dark slot with the rarity outline (white while selected), the portrait, name, level,
	-- and marks for the loadout slot it is in and for LOCKED
	local function unitCard(order, name, instance)
		local rarity = Config.RarityOf(name)
		local selected = instance.Id == selectedInvUid
		local card = make("TextButton", {
			LayoutOrder = order,
			BackgroundColor3 = selected and C.CARD_SELECTED or C.SLOT,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
		}, unitsScroll)
		make("UIStroke", {
			Color = selected and C.WHITE or rarity.Color,
			Thickness = selected and 4 or 3,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, card)
		makePortrait(card, name)
		do
			-- role tag (#63) and LIMITED tag (#25) in the card's top corners
			local role, roleColor = Config.RoleOf(name)
			label(card, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(80, 14), Text = role, TextSize = 12, TextColor3 = roleColor, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })
			if Config.Units[name].Limited then
				label(card, { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(80, 14), Text = "LIMITED", TextSize = 12, TextColor3 = C.rgb(255, 110, 150), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
			end
		end
		label(card, { Position = UDim2.fromOffset(4, 92), Size = UDim2.new(1, -8, 0, 22), Text = Config.DisplayName(name), TextSize = 18, TextColor3 = rarity.Color })
		label(card, {
			Position = UDim2.fromOffset(0, 114), Size = UDim2.new(1, 0, 0, 20),
			Text = ("LV %d/%d"):format(instance.Level, Config.MaxUnitLevel(name)),
			TextSize = 16, TextColor3 = C.GOLD,
		})
		local stats = Config.ScaledStats(name, 1, instance.Level, Config.UnitMods(instance, profile.Artifacts))
		label(card, { Position = UDim2.fromOffset(4, 136), Size = UDim2.new(1, -8, 0, 18), Text = Config.UnitSummary(name, stats), TextSize = 13, TextColor3 = C.TEXT_DIM })
		-- marks on the portrait's bottom edge: the loadout slot (green) on the left, a lock on the right
		local slot = loadoutSlotOf(instance.Id)
		if slot then
			tag(card, "E" .. slot, ui.theme.roles.confirm.Base, UDim2.fromOffset(8, 72))
		end
		if instance.Locked then
			local lock = MenuKit.icon("Lock", 2)
			lock.AnchorPoint = Vector2.new(1, 0)
			lock.Position = UDim2.new(1, -10, 0, 70)
			lock.ZIndex = 3
			lock.Parent = card
		end
		card.MouseButton1Click:Connect(function()
			selectedInvUid = instance.Id
			pickingSlotFor = nil
			sellConfirmUntil = 0
			refreshInventory()
		end)
	end

	local function refreshUnitGrid()
		screen.clear(unitsScroll)
		local owned = ownedUnitsSorted()
		for i, u in ipairs(owned) do unitCard(i, u.Name, u) end
		if #owned == 0 then
			label(unitsScroll, { Size = UDim2.fromOffset(140, 60), Text = filterMode == "All" and "NO UNITS YET" or "NONE", TextSize = 16, TextColor3 = C.TEXT_DIM })
		end
		local total = 0
		if profile then for _ in pairs(profile.Units) do total += 1 end end
		tabs.Buttons[1].Text = ("UNITS %d/%d"):format(total, Config.MaxUnitsOwned)
		sortButton.Text = "SORT: " .. string.upper(sortMode)
		filterButton.Text = "SHOW: " .. string.upper(filterMode)
	end

	-- slot holding ANOTHER copy of the same unit type as u (the loadout allows one copy per unit)
	local function sameTypeSlot(u)
		for slot, id in ipairs(profile.Loadout) do
			local other = id ~= u.Id and profile.Units[id]
			if other and other.Name == u.Name then return slot end
		end
		return nil
	end

	local function firstAbility(name)
		for i, lv in ipairs(Config.Units[name].Levels) do
			if lv.Ability then return i, lv.Ability end
		end
		return nil
	end

	local function refreshDetail()
		local u = profile and selectedInvUid and profile.Units[selectedInvUid]
		detailEmpty.Visible = not u
		detailContent.Visible = u ~= nil
		if not u then return end
		local name = u.Name
		local rarity = Config.RarityOf(name)
		local maxLevel = Config.MaxUnitLevel(name)

		detailPortrait:ClearAllChildren()
		makePortrait(detailPortrait, name)
		dName.Text = string.upper(Config.DisplayName(name))
		local trait = Config.Traits[u.Trait or ""] -- TRAIT ROLL trait (#20)
		dSub.Text = ("%s   LV %d/%d%s"):format(string.upper(Config.Units[name].Rarity or ""), u.Level, maxLevel,
			trait and ("   " .. string.upper(trait.Name)) or "")
		dSub.TextColor3 = rarity.Color

		if u.Level >= maxLevel then
			xpBar.set(1, "MAX LEVEL")
		else
			local need = Config.XpToNext(u.Level)
			xpBar.set((u.XP or 0) / need, ("%s / %s XP"):format(fmt(u.XP or 0), fmt(need)))
		end

		local mods = Config.UnitMods(u, profile.Artifacts)
		local stats = Config.ScaledStats(name, 1, u.Level, mods)
		local nextStats = u.Level < maxLevel and Config.ScaledStats(name, 1, u.Level + 1, mods)
		if Config.UnitType(name) then
			-- farms, buffers, summoners...: their own main stat instead of damage / range / speed
			dDamage.Text = Config.UnitSummary(name, stats)
			dRange.Text = ""
			dSpeed.Text = ""
		else
			dDamage.Text = "DAMAGE  " .. fmtNum(stats.Damage) .. (nextStats and ("  (next " .. fmtNum(nextStats.Damage) .. ")") or "")
			dRange.Text = "RANGE   " .. fmtNum(stats.Range)
			dSpeed.Text = "SPA     " .. spaText(stats.Cooldown)
		end
		local abilityLevel, ability = firstAbility(name)
		dAbility.Text = ability and ("UP%d: %s"):format(abilityLevel, Config.DescribeAbility(ability)) or ""

		local slot = loadoutSlotOf(u.Id)
		local sameType = not slot and sameTypeSlot(u) -- another copy of this unit is equipped
		if pickingSlotFor == u.Id then
			dState.Text = "PICK A LOADOUT SLOT ABOVE"
			dState.TextColor3 = C.GOLD
		elseif slot then
			dState.Text = "EQUIPPED IN SLOT " .. slot
			dState.TextColor3 = C.GREEN
		elseif sameType then
			dState.Text = "SAME UNIT IN SLOT " .. sameType
			dState.TextColor3 = C.GOLD
		else
			dState.Text = "NOT EQUIPPED"
			dState.TextColor3 = C.TEXT_DIM
		end
		equipButton.Text = slot and "UNEQUIP" or (sameType and ("SWAP (SLOT %d)"):format(sameType))
			or (pickingSlotFor == u.Id and "CANCEL" or "EQUIP")
		setButtonColor(equipButton, slot and "danger" or "confirm")

		local essence = profile.Items.WispEssence or 0
		local canFeed = essence > 0 and u.Level < maxLevel
		setButtonColor(feed1Button, canFeed and "nav" or "disabled")
		setButtonColor(feed10Button, canFeed and "nav" or "disabled")
		dEssence.Text = ("ESSENCE x%s  (+%d XP EACH)"):format(fmt(essence), Config.Leveling.XpPerEssence)

		lockButton.Text = u.Locked and "UNLOCK" or "LOCK"
		ui.setIcon(lockButton, u.Locked and "Lock" or "Unlock", 2, nil, true)
		local sellable = not u.Locked and not slot and not Config.Units[name].Unobtainable
		if os.clock() < sellConfirmUntil and sellable then
			sellButtonInv.Text = "CONFIRM?"
		else
			sellButtonInv.Text = ("SELL +%dG"):format(rarity.SellGold)
		end
		setButtonColor(sellButtonInv, sellable and "danger" or "disabled")
	end

	-- one row per material: its icon in a slot, name, description and how many the player has
	local function refreshMaterials()
		screen.clear(materialsScroll)
		for i, key in ipairs(Config.MaterialOrder) do
			local mat = Config.Materials[key]
			local count = profile and profile.Items[key] or 0
			local row = make("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = C.CARD, BorderSizePixel = 0 }, materialsScroll)
			make("UIStroke", { Color = C.PANEL_EDGE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, row)
			local iconSlot = ui.slot(row, { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(44, 44) })
			local icon = MenuKit.icon(key, 4)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			icon.Parent = iconSlot
			label(row, { Position = UDim2.fromOffset(66, 6), Size = UDim2.new(1, -200, 0, 28), Text = string.upper(mat.Name), TextSize = 22, TextColor3 = mat.Color, TextXAlignment = Enum.TextXAlignment.Left })
			label(row, { Position = UDim2.fromOffset(66, 34), Size = UDim2.new(1, -200, 0, 22), Text = mat.Desc, TextSize = 14, TextColor3 = C.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left })
			label(row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(120, 36), Text = "x" .. fmt(count), TextSize = 28, TextColor3 = C.GOLD, TextXAlignment = Enum.TextXAlignment.Right })
		end
	end

	refreshInventory = function()
		unitsView.Visible = inventoryTab == "Units"
		materialsView.Visible = inventoryTab == "Materials"
		sortButton.Visible = inventoryTab == "Units"
		filterButton.Visible = inventoryTab == "Units"
		tabs.select(inventoryTab == "Units" and 1 or 2)
		if selectedInvUid and not (profile and profile.Units[selectedInvUid]) then
			selectedInvUid, pickingSlotFor = nil, nil -- sold
		end
		refreshLoadoutStrip()
		refreshUnitGrid()
		refreshDetail()
		refreshMaterials()
	end

	-- ===== actions =====
	for slot, s in pairs(slotButtons) do
		s.Button.MouseButton1Click:Connect(function()
			if pickingSlotFor then
				local uid = pickingSlotFor
				pickingSlotFor = nil
				if screen.call(Remote.EquipUnit, uid, slot) then screen.say("Equipped in slot " .. slot, C.GREEN) end
				refreshInventory()
			else
				local u = slotUnit(slot)
				if u then
					selectedInvUid = u.Id
					refreshInventory()
				end
			end
		end)
	end

	equipButton.MouseButton1Click:Connect(function()
		local u = profile and selectedInvUid and profile.Units[selectedInvUid]
		if not u then return end
		local slot = loadoutSlotOf(u.Id)
		local sameType = sameTypeSlot(u)
		if slot then
			if screen.call(Remote.EquipUnit, "", slot) then screen.say("Removed from slot " .. slot) end
		elseif sameType then
			-- only one copy of each unit in the loadout: this copy replaces the other one
			if screen.call(Remote.EquipUnit, u.Id, sameType) then screen.say(("Swapped into slot %d"):format(sameType), C.GREEN) end
		elseif pickingSlotFor == u.Id then
			pickingSlotFor = nil
			screen.say("")
		elseif table.find(profile.Loadout, "") then
			if screen.call(Remote.EquipUnit, u.Id, nil) then screen.say(Config.DisplayName(u.Name) .. " equipped", C.GREEN) end
		else
			pickingSlotFor = u.Id
			screen.say("Loadout full: click the slot to replace", C.GOLD)
		end
		refreshInventory()
	end)

	local function feed(amount)
		local u = profile and selectedInvUid and profile.Units[selectedInvUid]
		if not u then return end
		local ok, used, gained = screen.call(Remote.FeedUnit, u.Id, amount)
		if ok then
			screen.say(("Fed %d Wisp Essence%s"):format(used, (gained or 0) > 0 and ("  -  LEVEL UP! (+" .. gained .. ")") or ""), C.GREEN)
		end
	end
	feed1Button.MouseButton1Click:Connect(function() feed(1) end)
	feed10Button.MouseButton1Click:Connect(function() feed(10) end)

	lockButton.MouseButton1Click:Connect(function()
		local u = profile and selectedInvUid and profile.Units[selectedInvUid]
		if u then screen.call(Remote.LockUnit, u.Id, not u.Locked) end
	end)

	-- selling needs a second click within 3 seconds
	sellButtonInv.MouseButton1Click:Connect(function()
		local u = profile and selectedInvUid and profile.Units[selectedInvUid]
		if not u then return end
		if u.Locked or loadoutSlotOf(u.Id) then
			screen.say(u.Locked and "Unlock this unit first" or "Unequip this unit first", C.RED)
			return
		end
		if os.clock() < sellConfirmUntil then
			sellConfirmUntil = 0
			local ok, gold = screen.call(Remote.SellUnits, { u.Id })
			if ok then screen.say(("Sold %s for %d Gold"):format(Config.DisplayName(u.Name), gold), Config.GoldColor) end
		else
			sellConfirmUntil = os.clock() + 3
			refreshDetail()
			task.delay(3.05, function()
				if screen.isOpen() then refreshDetail() end
			end)
		end
	end)

	sortButton.MouseButton1Click:Connect(function()
		local i = table.find(SORT_MODES, sortMode) or 1
		sortMode = SORT_MODES[i % #SORT_MODES + 1]
		refreshInventory()
	end)
	filterButton.MouseButton1Click:Connect(function()
		local modes = { "All" }
		for _, r in ipairs(Config.RarityOrder) do table.insert(modes, r) end
		local i = table.find(modes, filterMode) or 1
		filterMode = modes[i % #modes + 1]
		refreshInventory()
	end)

	screen.onClose = function()
		pickingSlotFor = nil
	end

	-- ===== API for ClientMain =====
	local api = {}
	function api.open()
		pickingSlotFor = nil
		screen.open()
		refreshInventory()
	end
	function api.close() screen.close() end
	function api.isOpen() return screen.isOpen() end
	function api.setProfile(p)
		profile = p
		screen.setProfile(p)
		if screen.isOpen() then refreshInventory() end
	end
	return api
end

return InventoryMenu
