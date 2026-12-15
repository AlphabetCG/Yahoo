-- TraitMenu: the TRAIT ROLL screen (#20). Pick a unit copy, see its trait, and roll a new one with a
-- Trait Stone, or a TOP trait with a Guaranteed Trait (#26: only the top tiers can come out).
-- A table shows the chance of every trait (the unit's own trait is outlined). The server
-- rolls (RollTrait); the names spin for a moment before the new trait is shown. A locked unit needs a
-- second press to confirm.
-- AUTO ROLL (the AutoTrait gamepass) keeps rolling with Trait Stones until one of the traits ticked in the
-- chances table comes out; SKIP ANIMATION (free, saved in profile.Settings.SkipTraitAnim) drops the spin.

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local MenuKit = require(script.Parent:WaitForChild("MenuKit"))

local TraitMenu = {}

function TraitMenu.init(ui)
	local Config, Remote = ui.Config, ui.Remote
	local make, label, pixelButton, setButtonColor = ui.make, ui.label, ui.pixelButton, ui.setButtonColor
	local C = ui.colors
	local screen = MenuKit.screen(ui, "TRAIT ROLL", 820, 560, { icon = "Dice", accent = C.rgb(120, 200, 255) })
	local profile = nil
	local selectedUid = nil
	local confirmUntil = 0 -- locked unit: a second press before this time rolls it
	local rolling = false  -- the names are spinning: refresh leaves the trait box alone
	local spin = 0         -- goes up on every roll, so an old spin loop stops
	local SPIN_SECONDS = 0.7
	local AUTO_GAP = 0.4   -- least seconds between two auto rolls (the server takes 3 rolls a second)
	local autoRun = nil    -- a new table for every auto roll that starts; nil = none is running
	local targets = {}     -- [trait key] = true: AUTO ROLL stops at these (the top traits to begin with)
	for key, t in pairs(Config.Traits) do
		if t.Tier >= 3 then targets[key] = true end
	end

	local function skipAnimation()
		return profile ~= nil and profile.Settings ~= nil and profile.Settings.SkipTraitAnim == true
	end

	local function traitText(key)
		local trait = Config.Traits[key or ""]
		if not trait then return "NO TRAIT", C.TEXT_DIM end
		return string.upper(trait.Name) .. "  " .. Config.DescribeMods(trait), Config.TraitTierColors[trait.Tier] or C.WHITE
	end

	-- ===== left: unit list =====
	local list = make("ScrollingFrame", {
		Size = UDim2.fromOffset(340, 440), BackgroundColor3 = C.rgb(20, 24, 40), BorderSizePixel = 0,
		ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	}, screen.content)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 14), PaddingBottom = UDim.new(0, 6) }, list)

	-- ===== right: the chosen unit =====
	local detail = make("Frame", { Position = UDim2.fromOffset(356, 0), Size = UDim2.fromOffset(424, 440), BackgroundColor3 = C.PANEL_LIGHT, BorderSizePixel = 0 }, screen.content)
	make("UIStroke", { Color = C.PANEL_EDGE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, detail)
	local portrait = make("Frame", { Size = UDim2.new(1, 0, 0, 100), BackgroundTransparency = 1 }, detail)
	local nameLabel = label(detail, { Position = UDim2.fromOffset(0, 100), Size = UDim2.new(1, 0, 0, 26), TextSize = 22, Text = "SELECT A UNIT", TextColor3 = C.TEXT_DIM })
	local traitBox = make("Frame", { Position = UDim2.fromOffset(16, 132), Size = UDim2.new(1, -32, 0, 44), BackgroundColor3 = C.PANEL_EDGE, BorderSizePixel = 0 }, detail)
	local traitLabel = label(traitBox, { Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0), TextScaled = true, Text = "" })
	make("UITextSizeConstraint", { MaxTextSize = 20 }, traitLabel)
	local traitScale = make("UIScale", { Scale = 1 }, traitLabel)
	local rollButton = pixelButton(detail, "ROLL", UDim2.fromOffset(136, 56), UDim2.new(0, 84, 0, 214), 22, C.GREEN_BTN, C.GREEN_EDGE, C.WHITE)
	local AUTO_BTN, AUTO_EDGE = C.rgb(110, 80, 200), C.rgb(44, 28, 96)
	local autoButton = pixelButton(detail, "AUTO ROLL", UDim2.fromOffset(128, 56), UDim2.new(0, 224, 0, 214), 16, AUTO_BTN, AUTO_EDGE, C.WHITE)
	-- Guaranteed Trait: a roll that can only give the top traits
	local GOLD_BTN, GOLD_EDGE = C.rgb(200, 140, 30), C.rgb(90, 56, 8)
	local topButton = pixelButton(detail, "TOP TRAIT\nROLL", UDim2.fromOffset(112, 56), UDim2.new(1, -72, 0, 214), 14, GOLD_BTN, GOLD_EDGE, C.WHITE)
	local _, stonesText = MenuKit.chip(ui, detail, "TraitStone", UDim2.fromOffset(16, 250), UDim2.fromOffset(96, 28), 3, 18, C.rgb(120, 200, 255))
	local _, topText = MenuKit.chip(ui, detail, "GuaranteedTrait", UDim2.fromOffset(118, 250), UDim2.fromOffset(96, 28), 3, 18, C.GOLD)
	local skipButton = pixelButton(detail, "SKIP ANIMATION: OFF", UDim2.fromOffset(184, 28), UDim2.new(0, 316, 0, 264), 13, C.GREY_BTN, nil, C.WHITE)

	-- the chance of every trait: one cell each, three per row (I / II / III of a kind side by side).
	-- Pressing a cell ticks / unticks that trait for AUTO ROLL
	label(detail, { Position = UDim2.fromOffset(16, 286), Size = UDim2.new(1, -32, 0, 18), Text = "CHANCES   (AUTO ROLL STOPS AT TICKED TRAITS)", TextSize = 13, TextColor3 = C.GOLD, TextXAlignment = Enum.TextXAlignment.Left })
	local odds = make("Frame", { Position = UDim2.fromOffset(16, 308), Size = UDim2.new(1, -32, 0, 124), BackgroundTransparency = 1 }, detail)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(126, 28), CellPadding = UDim2.fromOffset(5, 4), SortOrder = Enum.SortOrder.LayoutOrder }, odds)
	local ticks = {} -- trait key -> the cell's check mark
	local oddsStrokes = {} -- trait key -> the cell's outline
	do
		local total = 0
		for _, key in ipairs(Config.TraitOrder) do total += Config.Traits[key].Weight end
		for i, key in ipairs(Config.TraitOrder) do
			local t = Config.Traits[key]
			local color = Config.TraitTierColors[t.Tier] or C.WHITE
			local cell = make("TextButton", { LayoutOrder = i, BackgroundColor3 = C.rgb(20, 24, 40), BorderSizePixel = 0, Text = "", AutoButtonColor = false }, odds)
			oddsStrokes[key] = make("UIStroke", { Color = C.PANEL_EDGE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, cell)
			make("Frame", { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = color, BorderSizePixel = 0 }, cell)
			local text = label(cell, {
				Position = UDim2.fromOffset(9, 3), Size = UDim2.new(1, -32, 1, -6), TextScaled = true, TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Left, Text = ("%s  %.1f%%"):format(string.upper(t.Name), t.Weight / total * 100),
			})
			make("UITextSizeConstraint", { MaxTextSize = 13, MinTextSize = 7 }, text)
			local tick = MenuKit.icon("Check", 2)
			tick.AnchorPoint = Vector2.new(1, 0.5)
			tick.Position = UDim2.new(1, -4, 0.5, 0)
			tick.Visible = targets[key] == true
			tick.Parent = cell
			ticks[key] = tick
			cell.MouseButton1Click:Connect(function()
				targets[key] = not targets[key] or nil
				ticks[key].Visible = targets[key] == true
			end)
		end
	end
	-- outlines the cell of the trait the chosen unit has now
	local function markTrait(key)
		for k, stroke in pairs(oddsStrokes) do
			stroke.Color = k == key and C.WHITE or C.PANEL_EDGE
		end
	end

	local refresh -- defined below

	local function units()
		local out = {}
		for _, u in pairs(profile and profile.Units or {}) do
			if Config.Units[u.Name] then table.insert(out, u) end
		end
		table.sort(out, function(a, b)
			local ra, rb = Config.RarityOf(a.Name).Order, Config.RarityOf(b.Name).Order
			if ra ~= rb then return ra > rb end
			if a.Level ~= b.Level then return a.Level > b.Level end
			return a.Id < b.Id
		end)
		return out
	end

	-- Can the chosen unit be rolled now? Says why not. Returns the unit and whether it is a locked unit
	-- whose second press (the confirmation) just came.
	local function ready(guaranteed)
		local unit = profile and selectedUid and profile.Units[selectedUid]
		if not unit then return nil end
		local item = guaranteed and "GuaranteedTrait" or "TraitStone"
		if (profile.Items and profile.Items[item] or 0) < 1 then
			screen.say("No " .. Config.Materials[item].Name .. (guaranteed and ": get one in the SHOP" or ": get them from DAILY rewards or the SHOP"), C.RED)
			return nil
		end
		local confirm = false
		if unit.Locked then
			if os.clock() > confirmUntil then
				confirmUntil = os.clock() + 3
				screen.say("This unit is LOCKED. Press again to roll its trait anyway.", C.GOLD)
				return nil
			end
			confirm = true
		end
		confirmUntil = 0
		return unit, confirm
	end

	-- One roll, with its animation. guaranteed = true: uses a Guaranteed Trait instead of a Trait Stone.
	-- Returns the new trait's key (nil when the server refused).
	local function rollOnce(unit, confirm, guaranteed)
		local skip = skipAnimation()
		-- the trait names spin while the server rolls (and for at least SPIN_SECONDS)
		rolling = true
		spin += 1
		local mine = spin
		local started = os.clock()
		if not skip then task.spawn(function()
			local keys = Config.TraitOrder
			while rolling and spin == mine do
				local t = Config.Traits[keys[math.random(#keys)]]
				traitLabel.Text = string.upper(t.Name)
				traitLabel.TextColor3 = Config.TraitTierColors[t.Tier] or C.WHITE
				task.wait(0.06)
			end
		end) end
		local ok, result = screen.call(Remote.RollTrait, unit.Id, confirm, guaranteed == true)
		local left = SPIN_SECONDS - (os.clock() - started)
		if ok and left > 0 and not skip then task.wait(left) end
		rolling = false
		refresh()

		if ok and typeof(result) == "table" then
			-- the reveal: the new trait pops in; a top trait flashes
			local text, color = traitText(result.NewTrait)
			traitLabel.Text, traitLabel.TextColor3 = text, color
			markTrait(result.NewTrait)
			if not skip then
				traitScale.Scale = 0.4
				TweenService:Create(traitScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
			local trait = Config.Traits[result.NewTrait]
			local top = trait ~= nil and trait.Tier >= 3
			if top and not skip then
				traitBox.BackgroundColor3 = C.WHITE
				TweenService:Create(traitBox, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundColor3 = C.PANEL_EDGE }):Play()
				screen.floatText("TOP TRAIT!", color)
			end
			screen.say(("New trait: %s%s"):format(trait and trait.Name or "?", top and "  (TOP TRAIT!)" or ""), top and C.GOLD or C.GREEN)
			return result.NewTrait
		end
		return nil
	end

	local function roll(guaranteed)
		if rolling or autoRun then return end
		local unit, confirm = ready(guaranteed)
		if unit then rollOnce(unit, confirm, guaranteed) end
	end
	rollButton.MouseButton1Click:Connect(function() roll(false) end)
	topButton.MouseButton1Click:Connect(function() roll(true) end)

	-- ===== AUTO ROLL (the AutoTrait gamepass; always on in Studio, to test it) =====
	local function stopAuto()
		autoRun = nil
		autoButton.Text = "AUTO ROLL"
		setButtonColor(autoButton, AUTO_BTN)
	end
	screen.onClose = stopAuto

	local function startAuto()
		if rolling then return end
		local pass = Config.Monetization.Passes.AutoTrait
		if not (ui.player:GetAttribute("Pass_AutoTrait") or RunService:IsStudio()) then
			if pass.Id == 0 then
				screen.say("The " .. pass.Name .. " gamepass is coming soon", C.GOLD)
			else
				MarketplaceService:PromptGamePassPurchase(ui.player, pass.Id)
			end
			return
		end
		if next(targets) == nil then
			screen.say("Tick the traits you want in the table first", C.RED)
			return
		end
		local chosen = profile and selectedUid and profile.Units[selectedUid]
		if chosen and targets[chosen.Trait or ""] then
			screen.say("This unit already has a trait you ticked", C.GOLD)
			return
		end
		local unit, confirm = ready(false)
		if not unit then return end

		local mine = {}
		autoRun = mine
		autoButton.Text = "STOP"
		setButtonColor(autoButton, C.RED_BTN)
		local rolls = 0
		while autoRun == mine do
			local started = os.clock()
			local trait = rollOnce(unit, confirm, false)
			if trait then rolls += 1 end
			if autoRun ~= mine then return end -- stopped, or the screen was closed
			if not trait then break end -- refused: the message says why
			if targets[trait] then
				screen.say(("Got %s after %d roll%s!"):format(Config.Traits[trait].Name, rolls, rolls == 1 and "" or "s"), C.GOLD)
				break
			end
			task.wait(math.max(0.15, AUTO_GAP - (os.clock() - started)))
			if autoRun == mine and (profile.Items.TraitStone or 0) < 1 then
				screen.say(("Out of Trait Stones after %d roll%s"):format(rolls, rolls == 1 and "" or "s"), C.RED)
				break
			end
		end
		if autoRun == mine then stopAuto() end
	end
	autoButton.MouseButton1Click:Connect(function()
		if autoRun then
			stopAuto()
			screen.say("Auto roll stopped", C.GOLD)
		else
			startAuto()
		end
	end)

	skipButton.MouseButton1Click:Connect(function()
		if not profile or not profile.Settings then return end
		profile.Settings.SkipTraitAnim = not skipAnimation()
		Remote.SetSetting:FireServer("SkipTraitAnim", profile.Settings.SkipTraitAnim)
		refresh()
	end)

	refresh = function()
		screen.clear(list)
		local all = units()
		if selectedUid and not (profile and profile.Units[selectedUid]) then selectedUid = nil end
		selectedUid = selectedUid or (all[1] and all[1].Id)
		for i, u in ipairs(all) do
			local row = make("TextButton", {
				LayoutOrder = i, Size = UDim2.new(1, 0, 0, 48), Text = "", AutoButtonColor = false,
				BackgroundColor3 = u.Id == selectedUid and C.rgb(70, 84, 128) or C.PANEL_LIGHT, BorderSizePixel = 0,
			}, list)
			make("UIStroke", { Color = u.Id == selectedUid and C.WHITE or Config.RarityOf(u.Name).Color, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, row)
			MenuKit.sprite(ui, row, u.Name, UDim2.fromOffset(26, 24), { height = 38 })
			label(row, { Position = UDim2.fromOffset(52, 2), Size = UDim2.new(1, -60, 0, 22), Text = ("%s  LV%d%s"):format(Config.DisplayName(u.Name), u.Level, u.Locked and "  [LOCK]" or ""), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Config.RarityOf(u.Name).Color })
			local text, color = traitText(u.Trait)
			local t = label(row, { Position = UDim2.fromOffset(52, 24), Size = UDim2.new(1, -60, 0, 18), Text = text, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color })
			make("UITextSizeConstraint", { MaxTextSize = 13 }, t)
			row.MouseButton1Click:Connect(function()
				if rolling or autoRun then return end
				selectedUid = u.Id
				confirmUntil = 0
				screen.say("")
				refresh()
			end)
		end

		local stones = profile and profile.Items and profile.Items.TraitStone or 0
		local tops = profile and profile.Items and profile.Items.GuaranteedTrait or 0
		stonesText.Text = tostring(stones)
		topText.Text = tostring(tops)
		local skip = skipAnimation()
		skipButton.Text = "SKIP ANIMATION: " .. (skip and "ON" or "OFF")
		setButtonColor(skipButton, skip and C.GREEN_BTN or C.GREY_BTN)
		setButtonColor(rollButton, stones > 0 and C.GREEN_BTN or C.GREY_BTN)
		setButtonColor(topButton, tops > 0 and GOLD_BTN or C.GREY_BTN)

		portrait:ClearAllChildren()
		local unit = profile and selectedUid and profile.Units[selectedUid]
		if unit then
			MenuKit.sprite(ui, portrait, unit.Name, UDim2.new(0.5, 0, 0.5, 4), { height = 84 })
			nameLabel.Text = ("%s  LV%d"):format(Config.DisplayName(unit.Name), unit.Level)
			nameLabel.TextColor3 = Config.RarityOf(unit.Name).Color
			if not rolling then
				traitLabel.Text, traitLabel.TextColor3 = traitText(unit.Trait)
				markTrait(unit.Trait)
			end
		else
			nameLabel.Text, nameLabel.TextColor3 = "NO UNITS", C.TEXT_DIM
			traitLabel.Text = ""
			markTrait(nil)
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

return TraitMenu
