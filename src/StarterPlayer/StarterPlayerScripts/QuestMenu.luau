-- QuestMenu: the QUESTS screen. A DAILY and a WEEKLY tab, one row per quest (Config.Quests): progress bar,
-- reward and CLAIM, with a countdown to the reset (midnight Thai time). The server counts the progress and
-- gives the rewards (ClaimQuest); the client only shows profile.Quests.

local MenuKit = require(script.Parent:WaitForChild("MenuKit"))

local QuestMenu = {}

function QuestMenu.init(ui)
	local Config, Remote = ui.Config, ui.Remote
	local make, label, pixelButton, setButtonColor, fmt = ui.make, ui.label, ui.pixelButton, ui.setButtonColor, ui.fmt
	local C = ui.colors
	local screen = MenuKit.screen(ui, "QUESTS", 780, 540, { icon = "Scroll", accent = C.rgb(240, 222, 176) })
	local profile = nil
	local tab = "Daily"
	local shownPeriod = nil -- the day / week on screen: a new one redraws it
	local refresh -- defined below

	local function now()
		return math.floor(workspace:GetServerTimeNow())
	end

	local function periodClaimable(period)
		if not profile then return false end
		for _, quest in ipairs(Config.Quests[period]) do
			local _, done, claimed = Config.QuestStatus(profile.Quests, period, quest, now())
			if done and not claimed then return true end
		end
		return false
	end

	local tabButtons = {}
	for i, period in ipairs(Config.Quests.Order) do
		local b = pixelButton(screen.content, string.upper(period), UDim2.fromOffset(170, 40), UDim2.fromOffset(88 + (i - 1) * 184, 22), 20)
		b.MouseButton1Click:Connect(function()
			tab = period
			screen.say("")
			refresh()
		end)
		tabButtons[period] = b
	end
	local countdown = label(screen.content, {
		Position = UDim2.new(1, -340, 0, 10), Size = UDim2.fromOffset(336, 24), TextSize = 16, TextColor3 = C.TEXT_DIM,
		TextXAlignment = Enum.TextXAlignment.Right, Text = "",
	})
	local list = make("Frame", { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -54), BackgroundTransparency = 1 }, screen.content)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

	local function claim(period, quest)
		local ok, result = screen.call(Remote.ClaimQuest, period, quest.Id)
		if ok and typeof(result) == "table" then
			screen.say("Quest reward claimed!", C.GREEN)
			screen.floatText(MenuKit.rewardText(ui, result.Rewards), C.GOLD)
		end
	end

	local function tick()
		local number, endsAt = Config.QuestPeriod(tab, now())
		if shownPeriod ~= tab .. number then refresh() end
		local left = math.max(0, endsAt - now())
		local days = left // 86400
		countdown.Text = ("RESETS IN %s%02d:%02d:%02d"):format(days > 0 and days .. "D " or "", (left % 86400) // 3600, (left % 3600) // 60, left % 60)
	end

	refresh = function()
		local period = tab
		local number = Config.QuestPeriod(period, now())
		shownPeriod = period .. number
		for p, b in pairs(tabButtons) do
			setButtonColor(b, p == period and C.BTN or C.GREY_BTN)
			b.Text = string.upper(p) .. (periodClaimable(p) and " !" or "")
		end
		screen.clear(list)
		for i, quest in ipairs(Config.Quests[period]) do
			local n, done, claimed = Config.QuestStatus(profile and profile.Quests, period, quest, now())
			local ready = done and not claimed
			local row = make("Frame", {
				LayoutOrder = i, Size = UDim2.new(1, 0, 0, 64), BorderSizePixel = 0,
				BackgroundColor3 = ready and C.rgb(48, 96, 64) or (claimed and C.rgb(24, 28, 44) or C.PANEL_LIGHT),
			}, list)
			make("UIStroke", { Color = (ready or quest.Kind == "All") and C.GOLD or C.PANEL_EDGE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, row)
			label(row, {
				Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(390, 24), Text = string.upper(quest.Text), TextSize = 17,
				TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = claimed and C.TEXT_DIM or C.WHITE,
			})
			local bar = make("Frame", { Position = UDim2.fromOffset(14, 34), Size = UDim2.fromOffset(390, 20), BackgroundColor3 = C.PANEL_EDGE, BorderSizePixel = 0 }, row)
			make("Frame", { Size = UDim2.fromScale(n / quest.Goal, 1), BackgroundColor3 = done and C.GREEN_BTN or C.rgb(80, 140, 220), BorderSizePixel = 0 }, bar)
			label(bar, { Size = UDim2.fromScale(1, 1), Text = ("%s / %s"):format(fmt(n), fmt(quest.Goal)), TextSize = 14, ZIndex = 2 })

			-- the reward: an icon and an amount per part
			local x = 424
			for _, part in ipairs(MenuKit.rewardParts(ui, quest.Reward)) do
				local icon = MenuKit.icon(part.Icon, 4)
				icon.AnchorPoint = Vector2.new(0, 0.5)
				icon.Position = UDim2.new(0, x, 0.5, 0)
				icon.Parent = row
				label(row, { Position = UDim2.fromOffset(x + 44, 10), Size = UDim2.fromOffset(120, 24), Text = "x" .. fmt(part.Amount), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left })
				label(row, { Position = UDim2.fromOffset(x + 44, 34), Size = UDim2.fromOffset(120, 18), Text = part.Name, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = part.Color })
				x += 100
			end

			local b = pixelButton(row, claimed and "CLAIMED" or "CLAIM", UDim2.fromOffset(124, 42), UDim2.new(1, -74, 0.5, 0), 17,
				ready and C.GREEN_BTN or C.GREY_BTN, ready and C.GREEN_EDGE or nil, C.WHITE)
			if ready then
				b.MouseButton1Click:Connect(function() claim(period, quest) end)
			end
		end
	end

	task.spawn(function()
		while true do
			if screen.isOpen() then tick() end
			task.wait(1)
		end
	end)

	local api = {}
	function api.open()
		screen.open()
		refresh()
		tick()
	end
	function api.close() screen.close() end
	function api.setProfile(p)
		profile = p
		screen.setProfile(p)
		if screen.isOpen() then refresh() end
	end
	-- is any quest reward waiting? (the "!" on the main menu's QUESTS button)
	function api.isClaimable()
		for _, period in ipairs(Config.Quests.Order) do
			if periodClaimable(period) then return true end
		end
		return false
	end
	return api
end

return QuestMenu
