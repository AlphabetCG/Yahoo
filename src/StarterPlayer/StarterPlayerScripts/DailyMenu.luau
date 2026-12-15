-- DailyMenu: the DAILY screen (#29). Seven day cards (Config.Daily.Rewards) with an icon per reward, the
-- day that can be claimed now, CLAIM, and a countdown to the next reset (midnight UTC). Opens by itself
-- the first time a player is in the main menu on a day they haven't claimed yet (ClientMain calls
-- api.openIfClaimable). The server decides everything (ClaimDaily); the client only shows the profile's
-- Daily = { Streak, LastClaimDay }. A missed day only pauses the streak (the next claim is the next day
-- of the cycle).

local TweenService = game:GetService("TweenService")
local MenuKit = require(script.Parent:WaitForChild("MenuKit"))

local DailyMenu = {}

function DailyMenu.init(ui)
	local Config, Remote = ui.Config, ui.Remote
	local make, label, pixelButton, setButtonColor, fmt = ui.make, ui.label, ui.pixelButton, ui.setButtonColor, ui.fmt
	local C = ui.colors
	local screen = MenuKit.screen(ui, "DAILY REWARDS", 860, 450, { icon = "Calendar" })
	local profile = nil
	local rewards = Config.Daily.Rewards
	local GEM_COLOR = C.GEMS
	local CARD_GAP, CARD_W = 8, 100 -- the last day's card takes the width that is left

	local function today()
		return math.floor(workspace:GetServerTimeNow() / 86400)
	end

	-- the cycle day that is (or was) claimed today, and whether it can be claimed now (same rule as the server)
	local function state()
		local d = profile and profile.Daily or { Streak = 0, LastClaimDay = -1 }
		local claimable = d.LastClaimDay < today()
		if not claimable then return d.Streak, false end
		return (d.Streak % #rewards) + 1, true
	end

	-- what a bundle gives: { { Icon, Amount, Name, Color } }
	local function parts(bundle)
		local list = {}
		if (bundle.Gems or 0) > 0 then
			table.insert(list, { Icon = "Gem", Amount = bundle.Gems, Name = "GEMS", Color = GEM_COLOR })
		end
		for _, key in ipairs(Config.MaterialOrder) do
			local n = bundle.Items and bundle.Items[key]
			if n then
				local mat = Config.Materials[key]
				table.insert(list, { Icon = key, Amount = n, Name = string.upper(mat.Name), Color = mat.Color })
			end
		end
		return list
	end

	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1 }, screen.content)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, CARD_GAP), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	local streakLabel = label(screen.content, { Position = UDim2.fromOffset(0, 208), Size = UDim2.new(1, 0, 0, 24), TextScaled = true, TextColor3 = C.TEXT_DIM, Text = "" })
	make("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 9 }, streakLabel)
	local claimButton = pixelButton(screen.content, "CLAIM", UDim2.fromOffset(300, 60), UDim2.new(0.5, 0, 0, 270), 30, "confirm")
	local countdown = label(screen.content, { Position = UDim2.fromOffset(0, 306), Size = UDim2.new(1, 0, 0, 22), TextSize = 15, TextColor3 = C.TEXT_DIM, Text = "" })

	local function refresh()
		screen.clear(row)
		local day, claimable = state()
		local lastWidth = 820 - (#rewards - 1) * (CARD_W + CARD_GAP)
		for i, bundle in ipairs(rewards) do
			local done = i < day or (i == day and not claimable)
			local isToday = i == day and claimable
			local big = i == #rewards -- the last day is the big prize
			local card = make("Frame", {
				LayoutOrder = i, Size = UDim2.fromOffset(big and lastWidth or CARD_W, 200), BorderSizePixel = 0,
				BackgroundColor3 = isToday and C.CARD_READY or (done and C.CARD_DONE or (big and C.CARD_FEATURED or C.CARD)),
			}, row)
			local stroke = make("UIStroke", {
				Color = (isToday or big) and C.GOLD or C.PANEL_EDGE, Thickness = isToday and 4 or 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}, card)
			if isToday then
				-- today's card glows between gold and white
				TweenService:Create(stroke, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Color = C.WHITE }):Play()
			end
			-- (a claimed day moves its name to the left, to make room for the check mark)
			label(card, {
				Position = UDim2.fromOffset(done and 8 or 0, 8), Size = UDim2.new(1, done and -8 or 0, 0, 24), Text = "DAY " .. i, TextSize = 18,
				TextColor3 = (isToday or big) and C.GOLD or C.WHITE, TextXAlignment = done and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,
			})

			-- one column per reward: icon, amount, name
			local holder = make("Frame", { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 116), BackgroundTransparency = 1 }, card)
			make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
			for n, part in ipairs(parts(bundle)) do
				local column = make("Frame", { LayoutOrder = n, Size = UDim2.fromOffset(80, 116), BackgroundTransparency = 1 }, holder)
				local icon = MenuKit.icon(part.Icon, 5)
				icon.AnchorPoint = Vector2.new(0.5, 0)
				icon.Position = UDim2.new(0.5, 0, 0, 4)
				icon.Parent = column
				label(column, { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 24), Text = fmt(part.Amount), TextSize = 20, TextColor3 = done and C.TEXT_DIM or C.WHITE })
				local name = label(column, { Position = UDim2.fromOffset(2, 78), Size = UDim2.new(1, -4, 0, 30), Text = part.Name, TextScaled = true, TextWrapped = true, TextColor3 = done and C.TEXT_DIM or part.Color })
				make("UITextSizeConstraint", { MaxTextSize = 12, MinTextSize = 7 }, name)
			end

			label(card, {
				Position = UDim2.new(0, 0, 1, -32), Size = UDim2.new(1, 0, 0, 24), TextSize = 14,
				Text = done and "CLAIMED" or (isToday and "TODAY" or ""), TextColor3 = done and C.GREEN or C.GOLD,
			})
			if big then
				-- the big prize: a crown in the corner
				local crown = MenuKit.icon("Crown", 3)
				crown.Position = UDim2.fromOffset(8, 8)
				crown.Parent = card
			end
			if done then
				local check = MenuKit.icon("Check", 3)
				check.AnchorPoint = Vector2.new(1, 0)
				check.Position = UDim2.new(1, -4, 0, 4)
				check.Parent = card
			end
		end
		claimButton.Text = claimable and "CLAIM" or "COME BACK TOMORROW"
		claimButton.TextSize = claimable and 30 or 18
		setButtonColor(claimButton, claimable and "confirm" or "disabled")
		streakLabel.Text = ("DAY %d OF %d CLAIMED   -   MISSING A DAY ONLY PAUSES YOUR STREAK"):format(claimable and day - 1 or day, #rewards)
	end

	claimButton.MouseButton1Click:Connect(function()
		local _, claimable = state()
		if not claimable then return end
		local ok, result = screen.call(Remote.ClaimDaily)
		if ok and typeof(result) == "table" then
			screen.say(("Day %d claimed!"):format(result.Day or 0), C.GREEN)
			-- the reward floats up: "+100 GEMS  +1 TRAIT STONE"
			local lines = {}
			if typeof(result.Rewards) == "table" then
				for _, part in ipairs(parts(result.Rewards)) do
					table.insert(lines, ("+%s %s"):format(fmt(part.Amount), part.Name))
				end
			end
			screen.floatText(#lines > 0 and table.concat(lines, "  ") or "CLAIMED!", C.GOLD)
		end
	end)

	-- countdown to the next reset (midnight UTC), while the screen is open
	task.spawn(function()
		while true do
			if screen.isOpen() then
				local left = math.max(0, (today() + 1) * 86400 - math.floor(workspace:GetServerTimeNow()))
				countdown.Text = ("NEXT REWARD IN %02d:%02d:%02d"):format(left // 3600, (left % 3600) // 60, left % 60)
			end
			task.wait(1)
		end
	end)

	local api = {}
	function api.open()
		screen.open()
		refresh()
	end
	function api.close() screen.close() end
	function api.isOpen() return screen.isOpen() end
	function api.setProfile(p)
		profile = p
		screen.setProfile(p)
		if screen.isOpen() then refresh() end
	end
	-- is today's reward still waiting? (the "!" on the main menu's DAILY button)
	function api.isClaimable()
		if not profile then return false end
		local _, claimable = state()
		return claimable
	end
	-- the popup on join: once per session, only when today's reward is still there
	local shownThisSession = false
	function api.openIfClaimable()
		if shownThisSession or not api.isClaimable() then return end
		shownThisSession = true
		api.open()
	end
	return api
end

return DailyMenu
