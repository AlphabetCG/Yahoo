-- MenuKit: the frame every main-menu screen shares (DAILY, SHOP, TRAIT ROLL, ARTIFACTS, QUESTS, INDEX): a dark backdrop,
-- a pixel panel that shrinks to fit small screens and pops in when it opens, a header with an icon, the
-- title and the player's Gems / Gold, an X button, a message line, and a helper that calls a
-- RemoteFunction and shows the server's answer. Built from UIKit (passed in as `ui` by ClientMain).
-- Also: small pixel icons (MenuKit.icon), unit sprites (MenuKit.sprite) and icon + number chips (MenuKit.chip).

local TweenService = game:GetService("TweenService")

local MenuKit = {}

-- ===== pixel icons =====
-- Character grids like PixelArt's. "x" = the tint colour passed to MenuKit.icon (default white) and
-- "X" = a darker shade of it; the other letters are fixed colours.
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local OUTLINE = rgb(12, 14, 24)
local ICONS = {
	Gem = {
		palette = { o = rgb(20, 60, 110), l = rgb(200, 244, 255), m = rgb(120, 220, 255), d = rgb(60, 150, 220) },
		rows = {
			"..ooooo..",
			".olllmmo.",
			"olllmmmdo",
			"ommmmmddo",
			".ommmddo.",
			"..ommdo..",
			"...odo...",
			"....o....",
		},
	},
	Gold = {
		palette = { o = rgb(120, 70, 10), y = rgb(255, 196, 60), l = rgb(255, 236, 150), d = rgb(210, 140, 30) },
		rows = {
			"..oooo..",
			".olllyo.",
			"olyddyyo",
			"olydyyyo",
			"oyydyydo",
			"oyyddydo",
			".oyyddo.",
			"..oooo..",
		},
	},
	TraitStone = {
		palette = { o = rgb(20, 50, 90), b = rgb(120, 200, 255), l = rgb(210, 240, 255), w = rgb(255, 255, 255) },
		rows = {
			"..oooo..",
			".obbbbo.",
			"oblbwbbo",
			"obbwwwbo",
			"obbbwbbo",
			"obbbbbbo",
			".obbbbo.",
			"..oooo..",
		},
	},
	GuaranteedTrait = {
		palette = { o = rgb(110, 60, 10), b = rgb(255, 196, 40), l = rgb(255, 240, 170), w = rgb(255, 255, 255) },
		rows = {
			"..oooo..",
			".obbbbo.",
			"oblbwbbo",
			"obbwwwbo",
			"obbbwbbo",
			"obbbbbbo",
			".obbbbo.",
			"..oooo..",
		},
	},
	Ticket = {
		palette = { o = OUTLINE, y = rgb(120, 232, 150), d = rgb(40, 130, 70) },
		rows = {
			"........",
			"oooooooo",
			"oyyoyyyo",
			".yyoydyo",
			".yyoydyo",
			"oyyoyyyo",
			"oooooooo",
			"........",
		},
	},
	WispEssence = {
		palette = { o = rgb(20, 70, 30), g = rgb(110, 220, 130), l = rgb(210, 255, 210) },
		rows = {
			"...oo...",
			"..oggo..",
			".oglggo.",
			".oglggo.",
			"ogllgggo",
			"oggggggo",
			".oggggo.",
			"..oooo..",
		},
	},
	VoidCrystal = {
		palette = { o = rgb(50, 20, 90), p = rgb(170, 90, 240), l = rgb(226, 190, 255), d = rgb(110, 50, 180) },
		rows = {
			"...oo...",
			"..olpo..",
			"..olpo..",
			".ollpdo.",
			".olppdo.",
			".olppdo.",
			"..opdo..",
			"...oo...",
		},
	},
	Calendar = {
		palette = { o = OUTLINE, r = rgb(226, 80, 80), w = rgb(255, 255, 255), g = rgb(150, 160, 190) },
		rows = {
			"oooooooo",
			"orrrrrro",
			"oooooooo",
			"owwwwwwo",
			"owgwgwwo",
			"owwwwwwo",
			"owgwgwwo",
			"oooooooo",
		},
	},
	Bag = {
		palette = { o = OUTLINE, y = rgb(255, 208, 84), d = rgb(200, 150, 40) },
		rows = {
			"..oooo..",
			".o....o.",
			"oooooooo",
			"oyyyyyyo",
			"oyddddyo",
			"oyyyyyyo",
			"oyyyyyyo",
			"oooooooo",
		},
	},
	Dice = {
		palette = { o = OUTLINE, w = rgb(236, 244, 255) },
		rows = {
			"oooooooo",
			"owwwwwwo",
			"owowwowo",
			"owwwwwwo",
			"owwwwwwo",
			"owowwowo",
			"owwwwwwo",
			"oooooooo",
		},
	},
	Ring = {
		palette = { o = OUTLINE, y = rgb(255, 208, 84), p = rgb(190, 110, 255) },
		rows = {
			"..oooo..",
			".oyyyyo.",
			"oyo..oyo",
			"oyo..oyo",
			".oyyyyo.",
			"..oppo..",
			"..oppo..",
			"...oo...",
		},
	},
	Scroll = {
		palette = { o = OUTLINE, w = rgb(240, 222, 176), d = rgb(176, 140, 90) },
		rows = {
			"oooooooo",
			"odddwwwo",
			"ooooooo.",
			".owwwwo.",
			".owddwo.",
			".owwwwo.",
			".owddwo.",
			".oooooo.",
		},
	},
	Book = {
		palette = { o = OUTLINE, b = rgb(80, 170, 220), w = rgb(255, 255, 255), y = rgb(255, 208, 84) },
		rows = {
			".oooooo.",
			"obbbbbbo",
			"obyyyybo",
			"obybbybo",
			"obyyyybo",
			"obbbbbbo",
			"owwwwwwo",
			".oooooo.",
		},
	},
	Crown = {
		palette = { y = rgb(255, 208, 84), d = rgb(200, 150, 40) },
		rows = {
			"........",
			"y..yy..y",
			"y..yy..y",
			"yy.yy.yy",
			"yyyyyyyy",
			"yyyyyyyy",
			"dddddddd",
			"........",
		},
	},
	Check = {
		palette = { g = rgb(116, 232, 116) },
		rows = {
			"........",
			".......g",
			"......gg",
			"g....gg.",
			"gg..gg..",
			".gggg...",
			"..gg....",
			"........",
		},
	},
	Sword = {
		palette = {},
		rows = {
			"......xx",
			".....xxx",
			"....xxx.",
			".X.xxx..",
			".XXxx...",
			"..XX....",
			".X.XX...",
			"X.......",
		},
	},
	Target = {
		palette = {},
		rows = {
			"..xxxx..",
			".x....x.",
			"x..XX..x",
			"x.XxxX.x",
			"x.XxxX.x",
			"x..XX..x",
			".x....x.",
			"..xxxx..",
		},
	},
	Bolt = {
		palette = {},
		rows = {
			"....xxx.",
			"...xxx..",
			"..xxx...",
			".xxxxxx.",
			"...xxx..",
			"..xxx...",
			".xxx....",
			".x......",
		},
	},
	-- UI icons (#72): they replace the emoji, which look different on every device
	Heart = {
		palette = { o = OUTLINE, r = rgb(232, 64, 80), l = rgb(255, 170, 176) },
		rows = {
			".ooo.ooo.",
			"orlrorrro",
			"orlrrrrro",
			"orrrrrrro",
			".orrrrro.",
			"..orrro..",
			"...oro...",
			"....o....",
		},
	},
	Skull = {
		palette = { o = OUTLINE, w = rgb(236, 236, 228), d = rgb(40, 40, 52) },
		rows = {
			".oooooo.",
			"owwwwwwo",
			"owddwddo",
			"owddwddo",
			"owwwwwwo",
			".owwwwo.",
			".owdwdo.",
			"..oooo..",
		},
	},
	Star = {
		palette = { o = rgb(120, 70, 10), y = rgb(255, 208, 60), l = rgb(255, 244, 180) },
		rows = {
			"....o....",
			"...oyo...",
			"ooooyoooo",
			"oyyylyyyo",
			".oyyyyyo.",
			"..oyyyo..",
			".oyyoyyo.",
			".oo...oo.",
		},
	},
	Potion = {
		palette = { o = OUTLINE, d = rgb(150, 100, 60), w = rgb(200, 230, 255), p = rgb(232, 80, 150), l = rgb(255, 190, 220) },
		rows = {
			"..oooo..",
			"..oddo..",
			"..owwo..",
			".owwwwo.",
			"oppppppo",
			"opplpppo",
			"oppppppo",
			".oooooo.",
		},
	},
	Cash = {
		palette = { o = rgb(20, 70, 36), g = rgb(110, 210, 110), d = rgb(60, 150, 70), l = rgb(210, 255, 200) },
		rows = {
			"........",
			"oooooooo",
			"ogdggdgo",
			"oggllggo",
			"oggllggo",
			"ogdggdgo",
			"oooooooo",
			"........",
		},
	},
	Lock = {
		palette = { o = OUTLINE, g = rgb(170, 180, 200), y = rgb(255, 208, 84), d = rgb(150, 100, 20) },
		rows = {
			"..oooo..",
			".og..go.",
			".og..go.",
			"oooooooo",
			"oyyyyyyo",
			"oyyddyyo",
			"oyyyyyyo",
			"oooooooo",
		},
	},
	Unlock = {
		palette = { o = OUTLINE, g = rgb(170, 180, 200), y = rgb(255, 208, 84), d = rgb(150, 100, 20) },
		rows = {
			"..oooo..",
			".og..go.",
			".og.....",
			"oooooooo",
			"oyyyyyyo",
			"oyyddyyo",
			"oyyyyyyo",
			"oooooooo",
		},
	},
	Clock = {
		palette = { o = OUTLINE, w = rgb(236, 244, 255), d = rgb(40, 44, 60) },
		rows = {
			"..oooo..",
			".owwwwo.",
			"owwdwwwo",
			"owwdwwwo",
			"owwddwwo",
			"owwwwwwo",
			".owwwwo.",
			"..oooo..",
		},
	},
	-- the icons below use the tint ("x") so they match the button they sit on
	Gear = {
		palette = {},
		rows = {
			".x.xx.x.",
			"xxxxxxxx",
			".xxXXxx.",
			"xxX..Xxx",
			"xxX..Xxx",
			".xxXXxx.",
			"xxxxxxxx",
			".x.xx.x.",
		},
	},
	List = {
		palette = {},
		rows = {
			"........",
			"xx.xxxxx",
			"........",
			"xx.xxxxx",
			"........",
			"xx.xxxxx",
			"........",
			"........",
		},
	},
	Arrow = {
		palette = {},
		rows = {
			"...x....",
			"...xx...",
			"xxxxxx..",
			"xxxxxxx.",
			"xxxxxxx.",
			"xxxxxx..",
			"...xx...",
			"...x....",
		},
	},
	Play = {
		palette = {},
		rows = {
			".x......",
			".xx.....",
			".xxx....",
			".xxxx...",
			".xxxx...",
			".xxx....",
			".xx.....",
			".x......",
		},
	},
	Pause = {
		palette = {},
		rows = {
			"........",
			".xx..xx.",
			".xx..xx.",
			".xx..xx.",
			".xx..xx.",
			".xx..xx.",
			".xx..xx.",
			"........",
		},
	},
	Retry = {
		palette = {},
		rows = {
			"..xxx.x.",
			".x...xx.",
			"x...xxx.",
			"x.......",
			"x......x",
			"x......x",
			".x....x.",
			"..xxxx..",
		},
	},
	Plus = {
		palette = {},
		rows = {
			"........",
			"...xx...",
			"...xx...",
			".xxxxxx.",
			".xxxxxx.",
			"...xx...",
			"...xx...",
			"........",
		},
	},
	Minus = {
		palette = {},
		rows = {
			"........",
			"........",
			"........",
			".xxxxxx.",
			".xxxxxx.",
			"........",
			"........",
			"........",
		},
	},
	Unknown = {
		palette = { o = OUTLINE, g = rgb(150, 160, 190) },
		rows = {
			"oooooooo",
			"oggggggo",
			"oggggggo",
			"oggggggo",
			"oggggggo",
			"oggggggo",
			"oggggggo",
			"oooooooo",
		},
	},
}

local iconTemplates = {}

-- A pixel icon, `px` screen pixels per art pixel. Returns a Frame of (width x px, height x px); set its
-- Position / AnchorPoint / Parent. Names: see ICONS (Config.Materials keys have one each).
function MenuKit.icon(name, px, tint)
	local def = ICONS[name] or ICONS.Unknown
	tint = tint or Color3.new(1, 1, 1)
	local key = name .. "|" .. tint:ToHex()
	local template = iconTemplates[key]
	if not template then
		template = Instance.new("Frame")
		template.BackgroundTransparency = 1
		template.BorderSizePixel = 0
		template.Size = UDim2.fromOffset(0, 0)
		local shade = tint:Lerp(Color3.new(0, 0, 0), 0.45)
		for y, row in ipairs(def.rows) do
			local x = 1
			while x <= #row do
				local ch = row:sub(x, x)
				local x2 = x
				while x2 < #row and row:sub(x2 + 1, x2 + 1) == ch do x2 += 1 end
				local color = (ch == "x" and tint) or (ch == "X" and shade) or def.palette[ch]
				if color then
					local f = Instance.new("Frame")
					f.BorderSizePixel = 0
					f.BackgroundColor3 = color
					f.Position = UDim2.fromOffset(x - 1, y - 1)
					f.Size = UDim2.fromOffset(x2 - x + 1, 1)
					f.Parent = template
				end
				x = x2 + 1
			end
		end
		iconTemplates[key] = template
	end
	local holder = Instance.new("Frame")
	holder.Name = name .. "Icon"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Size = UDim2.fromOffset(#def.rows[1] * px, #def.rows * px)
	local scaler = template:Clone()
	local scale = Instance.new("UIScale")
	scale.Scale = px
	scale.Parent = scaler
	scaler.Parent = holder
	return holder
end

-- A unit's sprite centred on `center`. opts.px = screen pixels per art pixel, or opts.height = how tall
-- the sprite should be on screen; opts.flip mirrors it; opts.silhouette
-- (a Color3) draws it in that one colour. Returns the holder Frame.
function MenuKit.sprite(ui, parent, name, center, opts)
	opts = opts or {}
	local w, h = ui.PixelArt.size(name)
	local px = opts.px or ((opts.height or 32) / h)
	local holder = ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = center,
		Size = UDim2.fromOffset(w * px, h * px), BackgroundTransparency = 1,
	}, parent)
	local scaler = ui.make("Frame", { Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }, holder)
	ui.make("UIScale", { Scale = px }, scaler)
	ui.PixelArt.sprite(name, { flip = opts.flip, silhouette = opts.silhouette }).Parent = scaler
	return holder
end

-- The parts of a reward bundle ({ Gems, Items }): { { Icon, Amount, Name, Color } }
function MenuKit.rewardParts(ui, bundle)
	local list = {}
	if (bundle.Gems or 0) > 0 then
		table.insert(list, { Icon = "Gem", Amount = bundle.Gems, Name = "GEMS", Color = rgb(120, 220, 255) })
	end
	for _, key in ipairs(ui.Config.MaterialOrder) do
		local n = bundle.Items and bundle.Items[key]
		if n then
			local mat = ui.Config.Materials[key]
			table.insert(list, { Icon = key, Amount = n, Name = string.upper(mat.Name), Color = mat.Color })
		end
	end
	return list
end

-- "+100 GEMS  +5 TRAIT STONE"
function MenuKit.rewardText(ui, bundle)
	local texts = {}
	for _, part in ipairs(MenuKit.rewardParts(ui, bundle)) do
		table.insert(texts, ("+%s %s"):format(ui.fmt(part.Amount), part.Name))
	end
	return table.concat(texts, "  ")
end

-- A dark chip with an icon on the left and a number on the right. Returns the chip and its TextLabel.
function MenuKit.chip(ui, parent, iconName, position, size, px, textSize, color)
	local C = ui.colors
	local chip = ui.make("Frame", {
		Position = position, Size = size, BackgroundColor3 = C.PANEL_EDGE, BackgroundTransparency = 0.2, BorderSizePixel = 0,
	}, parent)
	local icon = MenuKit.icon(iconName, px)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 4, 0.5, 0)
	icon.Parent = chip
	local left = icon.Size.X.Offset + 8
	local text = ui.label(chip, {
		Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -(left + 6), 1, 0), Text = "0", TextScaled = true,
		TextColor3 = color or C.WHITE, TextXAlignment = Enum.TextXAlignment.Right,
	})
	ui.make("UITextSizeConstraint", { MaxTextSize = textSize, MinTextSize = 8 }, text)
	return chip, text
end

-- Returns a screen table:
--   panel, content (Frame below the header), say(text, color), call(remote, ...) -> success, a, b,
--   floatText(text, color) (a big line that rises and fades), setProfile(p) (Gems / Gold in the header),
--   open(), close(), isOpen(), onClose (set it to a function to hear about closing)
-- opts: icon = an ICONS name shown next to the title
function MenuKit.screen(ui, title, W, H, opts)
	opts = opts or {}
	local make, label, pixelButton, pixelPanel = ui.make, ui.label, ui.pixelButton, ui.pixelPanel
	local C = ui.colors
	local DIM = 0.45 -- the backdrop's transparency while the screen is open
	local screen = {}

	local dim = make("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.BLACK, BackgroundTransparency = DIM,
		BorderSizePixel = 0, Text = "", AutoButtonColor = false, Visible = false,
	}, ui.popupGui)
	local panel = pixelPanel(dim, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Active = true })
	local scale = make("UIScale", { Scale = 1 }, panel)

	local opened = false
	local generation = 0 -- goes up on every open / close, so a late "hide" from an old close does nothing
	local fitScale = 1
	local popTween = nil
	local function measure()
		local size = dim.AbsoluteSize
		if size.X > 0 then fitScale = math.min(1, (size.X - 24) / W, (size.Y - 24) / H) end
	end
	dim:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		measure()
		if opened then
			if popTween then popTween:Cancel() end
			scale.Scale = fitScale
		end
	end)

	-- header (UIKit.header): the gradient bar with the icon + title in the middle, the Gems / Gold chips
	-- on the left (the same on every screen: no accent colour)
	local header = ui.header(panel, title, { y = 6, icon = opts.icon })
	local o = ui.theme.size.HEADER_OVERHANG
	local _, gemsText = MenuKit.chip(ui, header, "Gem", UDim2.fromOffset(o + 6, 4), UDim2.fromOffset(116, 21), 2, 15, C.GEMS)
	local _, goldText = MenuKit.chip(ui, header, "Gold", UDim2.fromOffset(o + 6, 27), UDim2.fromOffset(116, 21), 2, 15, ui.Config.GoldColor)

	local closeButton = pixelButton(panel, "X", UDim2.fromOffset(44, 44), UDim2.new(1, -34, 0, 32), 20, "danger")
	local message = label(panel, { Position = UDim2.new(0, 20, 1, -42), Size = UDim2.new(1, -40, 0, 30), TextScaled = true, TextColor3 = C.TEXT_DIM, Text = "" })
	make("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 10 }, message)

	screen.panel = panel
	screen.content = make("Frame", { Position = UDim2.fromOffset(20, 66), Size = UDim2.new(1, -40, 1, -116), BackgroundTransparency = 1 }, panel)

	function screen.say(text, color)
		message.Text = text or ""
		message.TextColor3 = color or C.TEXT_DIM
	end

	-- a big line in the middle of the panel that rises and fades (a reward, a top trait...)
	function screen.floatText(text, color)
		local t = label(panel, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -40, 0, 44),
			Text = text, TextSize = 32, TextColor3 = color or C.GOLD, ZIndex = 50,
		})
		local info = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(t, info, { Position = UDim2.new(0.5, 0, 0.5, -90) }):Play()
		TweenService:Create(t, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(1.2, function() t:Destroy() end)
	end

	function screen.setProfile(p)
		gemsText.Text = ui.fmt(p and p.Gems or 0)
		goldText.Text = ui.fmt(p and p.Gold or 0)
	end

	local busy = false
	function screen.call(remote, ...)
		if busy then return false end
		busy = true
		local args = table.pack(...)
		local ok, success, a, b = pcall(function() return remote:InvokeServer(table.unpack(args, 1, args.n)) end)
		busy = false
		if not ok then
			screen.say("Something went wrong, try again", C.RED)
			return false
		end
		if not success then screen.say(tostring(a or "Not possible"), C.RED) end
		return success, a, b
	end

	function screen.isOpen() return opened end
	function screen.open()
		if opened then return end
		opened = true
		generation += 1
		screen.say("")
		dim.Visible = true
		measure()
		-- pop in: the panel grows to its size while the backdrop fades in
		if popTween then popTween:Cancel() end
		scale.Scale = fitScale * 0.82
		dim.BackgroundTransparency = 1
		popTween = TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fitScale })
		popTween:Play()
		TweenService:Create(dim, TweenInfo.new(0.15), { BackgroundTransparency = DIM }):Play()
	end
	function screen.close()
		if not opened then return end
		opened = false
		generation += 1
		local mine = generation
		if popTween then popTween:Cancel() end
		popTween = TweenService:Create(scale, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = fitScale * 0.9 })
		popTween:Play()
		TweenService:Create(dim, TweenInfo.new(0.1), { BackgroundTransparency = 1 }):Play()
		task.delay(0.1, function()
			if generation == mine then dim.Visible = false end
		end)
		if screen.onClose then screen.onClose() end
	end
	closeButton.MouseButton1Click:Connect(screen.close)

	-- clears a container but keeps its layout objects
	function screen.clear(container)
		for _, child in ipairs(container:GetChildren()) do
			if not child:IsA("UIGridStyleLayout") and not child:IsA("UIPadding") then child:Destroy() end
		end
	end

	return screen
end

return MenuKit
