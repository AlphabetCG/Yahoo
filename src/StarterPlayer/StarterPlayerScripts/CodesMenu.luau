-- CodesMenu: the CODES screen (#28). A text box and REDEEM. The server checks the code
-- (ServerScriptService.Codes: the list never reaches the client) and answers with the rewards or with
-- why it didn't work (invalid / expired / already used / too many tries).

local MenuKit = require(script.Parent:WaitForChild("MenuKit"))

local CodesMenu = {}

function CodesMenu.init(ui)
	local Config, Remote = ui.Config, ui.Remote
	local make, label, pixelButton, fmt = ui.make, ui.label, ui.pixelButton, ui.fmt
	local C = ui.colors
	local screen = MenuKit.screen(ui, "CODES", 560, 330, { icon = "Ticket", accent = C.rgb(120, 232, 150) })

	label(screen.content, {
		Size = UDim2.new(1, 0, 0, 40), TextSize = 16, TextWrapped = true, TextColor3 = C.TEXT_DIM,
		Text = "Type a code to get free rewards. Each code works once per account.",
	})
	local box = make("TextBox", {
		Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = C.PANEL_EDGE, BorderSizePixel = 0,
		Font = Enum.Font.Arcade, TextSize = 26, TextColor3 = C.WHITE, PlaceholderText = "ENTER CODE", PlaceholderColor3 = C.TEXT_DIM,
		Text = "", ClearTextOnFocus = false,
	}, screen.content)
	make("UIStroke", { Color = C.rgb(120, 232, 150), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	local redeemButton = pixelButton(screen.content, "REDEEM", UDim2.fromOffset(260, 56), UDim2.new(0.5, 0, 0, 150), 26, C.GREEN_BTN, C.GREEN_EDGE, C.WHITE)

	-- "+200 GEMS  +2 TRAIT STONE"
	local function describe(rewards)
		local parts = {}
		if (rewards.Gems or 0) > 0 then table.insert(parts, ("+%s GEMS"):format(fmt(rewards.Gems))) end
		for _, key in ipairs(Config.MaterialOrder) do
			local n = rewards.Items and rewards.Items[key]
			if n then table.insert(parts, ("+%s %s"):format(fmt(n), string.upper(Config.Materials[key].Name))) end
		end
		return table.concat(parts, "  ")
	end

	local function redeem()
		local text = box.Text
		if text:gsub("%s", "") == "" then
			screen.say("Type a code first", C.GOLD)
			return
		end
		local ok, result = screen.call(Remote.RedeemCode, text)
		if ok and typeof(result) == "table" then
			box.Text = ""
			local rewards = typeof(result.Rewards) == "table" and describe(result.Rewards) or ""
			screen.say(("Code %s redeemed!"):format(tostring(result.Code)), C.GREEN)
			screen.floatText(rewards ~= "" and rewards or "REDEEMED!", C.GOLD)
		end
	end
	redeemButton.MouseButton1Click:Connect(redeem)
	box.FocusLost:Connect(function(enterPressed)
		if enterPressed then redeem() end
	end)

	local api = {}
	function api.open() screen.open() end
	function api.close() screen.close() end
	function api.setProfile(p) screen.setProfile(p) end
	return api
end

return CodesMenu
