-- ClientMain (pixel-art version): menu, HUD, shop, upgrades, settings, input.
-- The game world itself is drawn by the WorldView module.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
-- phones and tablets: always landscape (either way up); the UI is laid out for a wide screen.
-- StarterGui.ScreenOrientation in the project files says the same, this covers places that don't.
playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local PixelArt = require(ReplicatedStorage:WaitForChild("PixelArt"))
local WorldView = require(ReplicatedStorage:WaitForChild("WorldView"))
-- the UI kit is loaded first, so even the "didn't finish loading" screen below can use it
local UITheme = require(script.Parent:WaitForChild("UITheme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local MenuKit = require(script.Parent:WaitForChild("MenuKit")) -- pixel icons
local PLACE_ROLE = Config.PlaceRole() -- "Lobby" (menus only), "Match" (stages) or "Single"
local IS_MATCH_PLACE = PLACE_ROLE == "Match"

-- If the server scripts fail to start, the remotes below never appear and the screen would stay
-- empty. After 10 seconds, say so (and what is missing) instead of showing nothing.
local waitingFor = "Remotes"
local startupGui = nil
task.delay(10, function()
	if not waitingFor then return end
	local C = UITheme.colors
	startupGui = UIKit.make("ScreenGui", { Name = "TDStartupGui", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100 })
	local back = UIKit.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.SLOT, BorderSizePixel = 0 }, startupGui)
	local panel = UIKit.pixelPanel(back, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.9, 0, 0, 280) })
	UIKit.make("UISizeConstraint", { MaxSize = Vector2.new(760, 280) }, panel)
	UIKit.header(panel, "LOADING PROBLEM", { y = 6, icon = "Skull" })
	UIKit.label(panel, {
		Position = UDim2.fromOffset(24, 76), Size = UDim2.new(1, -48, 0, 90), TextWrapped = true, TextSize = 22, TextColor3 = C.GOLD,
		Text = "The game didn't finish loading (stuck at: " .. tostring(waitingFor) .. ")",
	})
	UIKit.label(panel, {
		Position = UDim2.fromOffset(24, 176), Size = UDim2.new(1, -48, 0, 80), TextWrapped = true, TextSize = 18, TextColor3 = C.TEXT_DIM,
		Text = "Check the logs: View > Output in Studio, or press F9 in the game (Client and Server tabs).",
	})
	startupGui.Parent = playerGui
end)
local function waitRemote(parent, name)
	waitingFor = name
	return parent:WaitForChild(name)
end

local remotes = waitRemote(ReplicatedStorage, "Remotes")
-- every RemoteEvent / RemoteFunction the client uses, by name (Remote.PlaceTower, ...)
local Remote = {}
for _, name in ipairs({
	"ReturnToMenu",
	"Surrender",
	"SetSpeed",
	"SetAutoSkip",
	"BeginMatch",
	"Retry",
	"PlaceTower",
	"UpgradeTower",
	"SellTower",
	"SetTargeting",
	"GetProfile",
	"ProfileUpdated",
	"SetSetting",
	"Summon",
	"StageRewards",
	"SkipWave",
	"LobbyState",
	"LobbyInvited",
	"LobbyCreate",
	"LobbyJoin",
	"LobbyLeave",
	"LobbyInvite",
	"LobbySetPrivacy",
	"LobbyStart",
	"LobbyMatchmake",
	"LobbyRefresh",
	"LobbyKick",
	"LobbyKicked",
	"EquipUnit",
	"LockUnit",
	"SellUnits",
	"FeedUnit",
	"RollTrait",
	"EquipArtifact",
	"ScrapArtifact",
	"ClaimDaily",
	"ClaimIndex",
	"ClaimQuest",
	"RedeemCode",
	"BuyWithGold",
}) do
	Remote[name] = waitRemote(remotes, name)
end
waitingFor = "loading the UI" -- cleared at the very end of this script

-- the player's saved data (settings, gems, units, items); filled in by the server
-- profile.Units = { [uid] = { Id, Name, Level, ... } }: one entry per owned unit
local profile = nil
local function unitCount(name)
	local n = 0
	if profile then
		for _, u in pairs(profile.Units) do
			if u.Name == name then n += 1 end
		end
	end
	return n
end
-- the unit copy in loadout slot `slot` (nil when the slot is empty)
local function slotUnit(slot)
	local uid = profile and profile.Loadout and profile.Loadout[slot]
	return (uid and uid ~= "" and profile.Units[uid]) or nil
end

-- the host (longest in the server) controls the match flow
local function isHost()
	return workspace:GetAttribute("HostId") == player.UserId
end
local HOST_ONLY = "Only the host can do that"
local towersFolder = workspace:WaitForChild("Towers")

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

-- ===== Pixel UI style =====
-- Colours and sizes live in UITheme, the shared components in UIKit (#72). The old local names stay so
-- the code below keeps reading the same. (UITheme, UIKit and MenuKit are required at the top.)
local C = UITheme.colors
local rgb = UITheme.rgb
local PANEL, PANEL_LIGHT, PANEL_EDGE, BORDER = C.PANEL, C.PANEL_LIGHT, C.PANEL_EDGE, C.BORDER
local GOLD, RED, GREEN, WHITE, BLACK, TEXT_DIM = C.GOLD, C.RED, C.GREEN, C.WHITE, C.BLACK, C.TEXT_DIM
local BTN, GREY_BTN = C.BTN, C.GREY_BTN
local GREEN_BTN, GREEN_EDGE = C.GREEN_BTN, C.GREEN_EDGE
local RED_BTN, RED_EDGE = C.RED_BTN, C.RED_EDGE

local make, fmt, label = UIKit.make, UIKit.fmt, UIKit.label
local pixelPanel, pixelButton, setButtonColor = UIKit.pixelPanel, UIKit.pixelButton, UIKit.setButtonColor
local scaledRoot, screenFit = UIKit.scaledRoot, UIKit.screenFit

local function currentState()
	return workspace:GetAttribute("State") or "Menu"
end

-- =====================================================================
--  THE WORLD (2D pixel art map, units, enemies)
-- =====================================================================
local SHOP_W = 200

local worldGui = make("ScreenGui", {
	Name = "TDWorldGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 0,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)
-- the Lobby place has no map (stages are played in the Match place), so nothing to draw there
if PLACE_ROLE ~= "Lobby" then
	waitingFor = "drawing the map: this place has no Workspace.Waypoints. Sync it with match.project.json (Rojo port 34873) and publish"
	WorldView.start(worldGui, { rightInset = SHOP_W, topInset = 176, bottomInset = 156 })
	waitingFor = "loading the UI"
	-- the server says which map the stage is on (workspace.MapId): switch to it and draw it
	do
		local function applyMap()
			local mapId = workspace:GetAttribute("MapId")
			if mapId and mapId ~= Config.CurrentMap and Config.SetMap(mapId) then WorldView.reloadMap() end
		end
		workspace:GetAttributeChangedSignal("MapId"):Connect(applyMap)
		applyMap()
	end
end

-- ===== Map camera: mouse wheel zooms; right/middle-drag, WASD / arrow keys or a finger drag pan; C re-centers
-- (touch: pinching and the + / - buttons zoom, see the Input section and the HUD)
local DRAG_THRESHOLD = 6   -- pixels a right-drag must move before it counts as panning (a plain right-click cancels)
local KEY_PAN_SPEED = 700  -- screen pixels per second for WASD / arrow keys
local mapDrag = nil        -- { Last = Vector2, Moved = bool } while a right/middle mouse button is held

local function isPanButton(t)
	return t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.MouseButton3
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not isPanButton(input.UserInputType) then return end
	mapDrag = { Last = UserInputService:GetMouseLocation(), Start = UserInputService:GetMouseLocation(), Moved = false }
end)

UserInputService.InputChanged:Connect(function(input, processed)
	if input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		WorldView.zoom(input.Position.Z > 0 and 1 or -1)
	elseif input.UserInputType == Enum.UserInputType.MouseMovement and mapDrag then
		local pos = UserInputService:GetMouseLocation()
		if not mapDrag.Moved and (pos - mapDrag.Start).Magnitude >= DRAG_THRESHOLD then
			mapDrag.Moved = true
		end
		if mapDrag.Moved then
			local d = pos - mapDrag.Last
			WorldView.pan(d.X, d.Y)
		end
		mapDrag.Last = pos
	end
end)

-- one-finger drag on touch screens (a tap does not pan, so tapping to place still works)
local lastTouchPan = nil
UserInputService.TouchPan:Connect(function(_, translation, _, state, processed)
	if processed or state == Enum.UserInputState.Begin then
		lastTouchPan = translation
		return
	end
	if lastTouchPan then
		local d = translation - lastTouchPan
		WorldView.pan(d.X, d.Y)
	end
	lastTouchPan = (state == Enum.UserInputState.End) and nil or translation
end)

local PAN_KEYS = {
	[Enum.KeyCode.A] = Vector2.new(1, 0), [Enum.KeyCode.Left] = Vector2.new(1, 0),
	[Enum.KeyCode.D] = Vector2.new(-1, 0), [Enum.KeyCode.Right] = Vector2.new(-1, 0),
	[Enum.KeyCode.W] = Vector2.new(0, 1), [Enum.KeyCode.Up] = Vector2.new(0, 1),
	[Enum.KeyCode.S] = Vector2.new(0, -1), [Enum.KeyCode.Down] = Vector2.new(0, -1),
}
RunService.RenderStepped:Connect(function(dt)
	if UserInputService:GetFocusedTextBox() then return end
	local dir = Vector2.zero
	for key, v in pairs(PAN_KEYS) do
		if UserInputService:IsKeyDown(key) then dir += v end
	end
	if dir.Magnitude > 0 then
		local d = dir.Unit * KEY_PAN_SPEED * dt
		WorldView.pan(d.X, d.Y)
	end
end)

-- =====================================================================
--  MAIN MENU (pixel forest scene like the reference)
-- =====================================================================
local menuGui = make("ScreenGui", {
	Name = "TDMenuGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 1,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local menu = make("Frame", {
	Name = "Menu",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = rgb(190, 222, 230),
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, menuGui)
make("UIGradient", {
	Color = ColorSequence.new(rgb(168, 206, 226), rgb(224, 240, 238)),
	Rotation = 90,
}, menu)

local MENU_PX = 6
local sceneHolder = make("Frame", { Name = "Scene", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, menu)
-- the player's equipped units stand on the grass (filled in by menuFx.refreshHeroes, further down)
make("Frame", { Name = "Heroes", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, menu)
-- main menu extras that applyProfile updates: setCurrency(p), refreshHeroes(), refreshBadges() (set further down)
local menuFx = {}

local function buildScene()
	sceneHolder:ClearAllChildren()
	local size = menu.AbsoluteSize
	if size.X < 10 then return end
	local scaler = make("Frame", { Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }, sceneHolder)
	make("UIScale", { Scale = MENU_PX }, scaler)
	local aw, ah = math.ceil(size.X / MENU_PX), math.ceil(size.Y / MENU_PX)
	local groundY = math.floor(ah * 0.78)
	local rng = Random.new(11)
	local R = PixelArt.rect

	-- blocky clouds
	-- (each one drifts slowly to the side and back)
	local function cloudAt(x, y, w, drift, seconds)
		local cloud = make("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 5), BackgroundTransparency = 1 }, scaler)
		R(cloud, 0, 2, w, 3, WHITE)
		R(cloud, 3, 0, w - 8, 3, WHITE)
		R(cloud, w - 7, 1, 4, 2, WHITE)
		TweenService:Create(cloud, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Position = UDim2.fromOffset(x + drift, y),
		}):Play()
	end
	cloudAt(math.floor(aw * 0.08), 6, 24, 16, 14)
	cloudAt(math.floor(aw * 0.62), 3, 30, -20, 18)
	cloudAt(math.floor(aw * 0.36), 14, 18, 12, 11)

	-- two rows of pale pine trees, like the distant forest in the reference
	local function pineRow(tone, spacing, baseY, jitter)
		local x = -8
		while x < aw + 8 do
			local pine = PixelArt.pine(tone)
			pine.Position = UDim2.fromOffset(x + rng:NextInteger(-2, 2), baseY - 24 + rng:NextInteger(-jitter, jitter))
			pine.Parent = scaler
			x += spacing
		end
	end
	local far = { mid = rgb(156, 192, 172), light = rgb(164, 200, 180), dark = rgb(146, 182, 164), trunk = rgb(146, 182, 164) }
	local mid = { mid = rgb(122, 166, 138), light = rgb(132, 176, 146), dark = rgb(110, 154, 128), trunk = rgb(110, 154, 128) }
	pineRow(far, 9, groundY - 2, 2)
	pineRow(mid, 11, groundY + 1, 2)

	-- grass with little tufts and flowers
	local grass, grassDark, grassLight = rgb(104, 178, 74), rgb(88, 158, 64), rgb(136, 204, 98)
	R(scaler, 0, groundY + 2, aw, ah - groundY, grass)
	R(scaler, 0, groundY + 2, aw, 2, grassLight)
	for _ = 1, math.floor(aw * (ah - groundY) / 60) do
		local x = rng:NextInteger(0, aw)
		local y = rng:NextInteger(groundY + 5, ah)
		local kind = rng:NextNumber()
		if kind < 0.45 then
			R(scaler, x, y, 4, 2, grassDark)
		elseif kind < 0.85 then
			R(scaler, x, y, 2, 1, grassLight)
			R(scaler, x, y - 1, 1, 1, grassLight)
		else
			R(scaler, x, y, 1, 1, (rng:NextNumber() < 0.5) and WHITE or rgb(255, 232, 110))
		end
	end
end
menu:GetPropertyChangedSignal("AbsoluteSize"):Connect(buildScene)
buildScene()

-- title: gold lettering with a thick pixel outline and a drop shadow, gently bobbing
local titleBox = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.2),
	Size = UDim2.fromScale(0.9, 0.16),
	BackgroundTransparency = 1,
}, menu)
do
	local function titleLayer(offset, color, z)
		return label(titleBox, {
			Position = offset, Size = UDim2.fromScale(1, 1), Text = "BITFENDERS", TextScaled = true,
			TextColor3 = color, TextStrokeTransparency = 1, ZIndex = z,
		})
	end
	titleLayer(UDim2.fromOffset(0, 10), PANEL_EDGE, 1) -- shadow
	for _, o in ipairs({ { -4, 0 }, { 4, 0 }, { 0, -4 }, { 0, 4 }, { -4, -4 }, { 4, -4 }, { -4, 4 }, { 4, 4 } }) do
		titleLayer(UDim2.fromOffset(o[1], o[2]), PANEL_EDGE, 2) -- outline
	end
	local top = titleLayer(UDim2.new(), WHITE, 3)
	make("UIGradient", { Color = ColorSequence.new(rgb(255, 240, 160), rgb(255, 170, 40)), Rotation = 90 }, top)
end
TweenService:Create(titleBox, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
	Position = UDim2.fromScale(0.5, 0.215),
}):Play()

-- PLAY (yellow), INVENTORY (blue) and SUMMON (pink): one centred group
local playButton = make("Frame", { -- the group frame; playButton becomes the PLAY button inside it
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.46, -42),
	Size = UDim2.fromOffset(340, 244),
	BackgroundTransparency = 1,
}, menu)
playButton = pixelButton(playButton, "PLAY", UDim2.fromOffset(340, 84), UDim2.new(0.5, 0, 0, 42), 44, "primary")
local inventoryButton = pixelButton(playButton.Parent, "INVENTORY", UDim2.fromOffset(340, 64), UDim2.new(0.5, 0, 0, 132), 30, "nav")
local summonMenuButton = pixelButton(playButton.Parent, "SUMMON", UDim2.fromOffset(340, 64), UDim2.new(0.5, 0, 0, 212), 30, "special")

-- currencies, top-right of the main menu: Gems and Gold bars with a + that opens the SHOP (made further
-- down, once the menu screens exist; filled in by applyProfile through menuFx.setCurrency)
local menuCurrency = make("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -24, 0, 60),
	Size = UDim2.fromOffset(372, 40),
	BackgroundTransparency = 1,
}, menu)
-- the title, buttons and currencies shrink on small screens (the forest scene behind them does not)
do
	local root = scaledRoot(menu)
	for _, g in ipairs({ titleBox, playButton.Parent, menuCurrency }) do
		g.Parent = root
	end
end

-- =====================================================================
--  HUD (respects the Roblox top bar so nothing is hidden under it)
-- =====================================================================
local hudGui = make("ScreenGui", {
	Name = "TDHudGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	DisplayOrder = 2,
	Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

-- (the base's lives are not in the HUD: WorldView shows a health bar over the castle)

-- cash
local cashPlate = pixelPanel(hudGui, { Size = UDim2.fromOffset(236, 44), Position = UDim2.fromOffset(16, 12) })
do
	local cashIcon = MenuKit.icon("Cash", 3)
	cashIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	cashIcon.Position = UDim2.fromOffset(24, 22)
	cashIcon.Parent = cashPlate
end
local cashValue = label(cashPlate, {
	Position = UDim2.fromOffset(46, 0),
	Size = UDim2.new(1, -54, 1, 0),
	TextSize = 26,
	TextColor3 = GOLD,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
})

-- round / time (centered over the map area)
local roundPlate = pixelPanel(hudGui, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(0.5, -SHOP_W / 2 + 26, 0, 12),
	Size = UDim2.fromOffset(230, 44),
})
local roundLabel = label(roundPlate, { Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -42, 1, 0), TextSize = 26, Text = "" })
local timePlate = pixelPanel(hudGui, {
	AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.new(0.5, -SHOP_W / 2 + 34, 0, 12),
	Size = UDim2.fromOffset(170, 44),
})
local timeLabel = label(timePlate, { Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -42, 1, 0), TextSize = 24, TextColor3 = GOLD, Text = "TIME 00:00" })
-- a pixel icon at the left end of each top plate: star = round, clock = time
for _, plate in ipairs({ { roundPlate, "Star" }, { timePlate, "Clock" } }) do
	local icon = MenuKit.icon(plate[2], 3)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 8, 0.5, 0)
	icon.Parent = plate[1]
end

local countdownPlate = pixelPanel(hudGui, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, -SHOP_W / 2, 0, 64),
	Size = UDim2.fromOffset(300, 34),
	Visible = false,
})
local countdownLabel = label(countdownPlate, { Size = UDim2.fromScale(1, 1), TextSize = 20, TextColor3 = GOLD, Text = "" })
-- SKIP: vote to start the next round now (everyone in the match has to agree)
local skipWaveButton = pixelButton(hudGui, "SKIP", UDim2.fromOffset(110, 34), UDim2.new(0.5, -SHOP_W / 2 + 214, 0, 81), 18, "nav")
skipWaveButton.Visible = false

-- prep phase: countdown + START MATCH button
local prepPanel = pixelPanel(hudGui, {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, -SHOP_W / 2, 1, -16),
	Size = UDim2.fromOffset(380, 120),
	Visible = false,
})
local prepTitle = label(prepPanel, {
	Position = UDim2.fromOffset(0, 8),
	Size = UDim2.new(1, 0, 0, 34),
	TextSize = 26,
	TextColor3 = GOLD,
	Text = "",
})
local startMatchButton = pixelButton(prepPanel, "START MATCH", UDim2.fromOffset(300, 56), UDim2.new(0.5, 0, 0, 80), 28, "primary")

-- settings (gear) button
-- the rail left of the unit shop: a dark strip behind the gear / lock / hide / zoom buttons, so the map
-- (which stops at its left edge, see the insets below) is never hidden under them
make("Frame", {
	Name = "Rail", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -SHOP_W, 0, 0), Size = UDim2.new(0, 66, 1, 0),
	BackgroundColor3 = PANEL_EDGE, BorderSizePixel = 0,
}, hudGui)
local gearButton = UIKit.iconButton(hudGui, "Gear", UDim2.fromOffset(48, 48), UDim2.new(1, -(SHOP_W + 36), 0, 36), "neutral", 3, GOLD)

-- error messages: red text on a dark plate
local notice = label(hudGui, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, -SHOP_W / 2, 0, 138),
	Size = UDim2.fromOffset(560, 30),
	BackgroundTransparency = 0.1,
	BackgroundColor3 = PANEL_EDGE,
	BorderSizePixel = 0,
	TextSize = 22,
	TextColor3 = RED,
	Text = "",
	Visible = false,
	ZIndex = 5,
})
UIKit.steppedOutline(notice, 3, PANEL_EDGE)
local noticeId = 0
local function notify(msg)
	noticeId += 1
	local id = noticeId
	notice.Text = msg
	notice.Visible = true
	task.delay(1.6, function()
		if noticeId == id then notice.Visible = false end
	end)
end

-- the hint (placing, prep, spectating) is a speech bubble; `hint` is its text, and the bubble shows
-- and hides with it
local hint = select(2, UIKit.bubble(hudGui, "Click to place   -   Right-click or Q to cancel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, -SHOP_W / 2, 0, 100),
	Size = UDim2.fromOffset(640, 32),
	Visible = false,
}, "none"))
hint.TextSize = 16
hint:GetPropertyChangedSignal("Visible"):Connect(function() hint.Parent.Visible = hint.Visible end)
hint.Visible = false
-- shown at the bottom while placing a unit: CANCEL (touch screens have no right-click or Q) and,
-- on touch, PLACE for the spot the player tapped (see touch below)
local placeBar = {
	Frame = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, -SHOP_W / 2, 1, -16),
		Size = UDim2.fromOffset(360, 64),
		BackgroundTransparency = 1,
		Visible = false,
	}, hudGui),
}
placeBar.Place = pixelButton(placeBar.Frame, "PLACE", UDim2.fromOffset(170, 64), UDim2.new(0, 85, 0.5, 0), 28, "disabled")
placeBar.Cancel = pixelButton(placeBar.Frame, "CANCEL", UDim2.fromOffset(170, 64), UDim2.new(1, -85, 0.5, 0), 28, "danger")

-- ===== Shop panel =====
local shop = make("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.new(0, SHOP_W, 1, 0),
	BackgroundColor3 = PANEL,
	BorderSizePixel = 0,
}, hudGui)
make("Frame", { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = PANEL_EDGE, BorderSizePixel = 0 }, shop)
make("Frame", { Position = UDim2.fromOffset(4, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = BORDER, BackgroundTransparency = 0.45, BorderSizePixel = 0 }, shop)
UIKit.header(shop, "UNITS", { y = 4, height = 38, textSize = 26 })
local list = make("ScrollingFrame", {
	Position = UDim2.fromOffset(10, 46),
	Size = UDim2.new(1, -18, 1, -46 - 86),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, shop)
make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, list)
make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 6) }, list)

local speedButton = pixelButton(shop, "SPEED  X1", UDim2.fromOffset(176, 56), UDim2.new(0.5, 2, 1, -44), 24, "nav")

-- =====================================================================
--  Placement / selection state
-- =====================================================================
local selectedUnit = nil            -- unit name chosen in the shop (placing mode)
local selectedUid = nil             -- ...the saved copy that will be placed
local selectedSlot = nil            -- ...and its loadout slot
local cards = {}
local placing = false
local selectedTower = nil           -- placed unit chosen for upgrading
local towerConns = {}

-- ===== Refine panel (bottom-left): in-match upgrades, targeting, sell =====
local ABILITY_COLORS = {} -- the colour of each status effect (Config.StatusEffects)
for kind, effect in pairs(Config.StatusEffects) do ABILITY_COLORS[kind] = effect.Color end

local upPanel = pixelPanel(hudGui, {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 16, 1, -16),
	Size = UDim2.fromOffset(300, 436),
	Visible = false,
})
-- Every text line shrinks to fit (TextScaled + a max size) instead of running out of the panel.
local function panelText(y, h, maxSize, props)
	props.Position = props.Position or UDim2.fromOffset(14, y)
	props.Size = props.Size or UDim2.new(1, -28, 0, h)
	props.TextScaled = true
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.Text = ""
	local l = label(upPanel, props)
	make("UITextSizeConstraint", { MaxTextSize = maxSize }, l)
	return l
end
-- header bar: the unit's name (the X sits on its right end), then its account level and in-match upgrade level
local upTitle = select(2, UIKit.header(upPanel, "", { y = 6, height = 40, textSize = 22 }))
local upLevel = panelText(52, 18, 16, { RichText = true })
local upClose = pixelButton(upPanel, "X", UDim2.fromOffset(34, 34), UDim2.new(1, -20, 0, 26), 20, "danger")
make("Frame", { Position = UDim2.fromOffset(12, 76), Size = UDim2.new(1, -24, 0, 3), BackgroundColor3 = BORDER, BackgroundTransparency = 0.5, BorderSizePixel = 0 }, upPanel)

-- a stat line with a pixel icon in front of it (refreshUpgradePanel picks the icon: row.Icon(name))
local function statRow(y)
	local row = panelText(y, 24, 20, { RichText = true, Position = UDim2.fromOffset(42, y), Size = UDim2.new(1, -56, 0, 24) })
	local slot = UIKit.slot(upPanel, { Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(24, 24) })
	local current = nil
	row:SetAttribute("Icon", "")
	row:GetAttributeChangedSignal("Icon"):Connect(function()
		local name = row:GetAttribute("Icon")
		if name == current then return end
		current = name
		local old = slot:FindFirstChild("RowIcon")
		if old then old:Destroy() end
		slot.Visible = name ~= ""
		if name ~= "" then
			local icon = MenuKit.icon(name, 2)
			icon.Name = "RowIcon"
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			icon.Parent = slot
		end
	end)
	slot.Visible = false
	return row
end
local rowDamage = statRow(86)
local rowRange = statRow(114)
local rowSpeed = statRow(142)
local upName = panelText(172, 20, 17, { TextColor3 = GOLD })
-- the ability the unit has now, or the one the next refine adds
local abilityLabel = panelText(194, 18, 15, {})
-- the Flower Mage (Buffer) bonus this unit gets right now
local buffLabel = panelText(214, 18, 15, { TextColor3 = rgb(255, 150, 200) })
local upButton = pixelButton(upPanel, "UPGRADE", UDim2.new(1, -104, 0, 54), UDim2.new(0, 112, 0, 266), 20, "confirm")
local upMaxButton = pixelButton(upPanel, "MAX", UDim2.fromOffset(76, 54), UDim2.new(1, -52, 0, 266), 22, "confirm")

-- targeting selector:  <  TARGET: FIRST  >  (hidden for units that don't shoot)
local targetPrev = pixelButton(upPanel, "<", UDim2.fromOffset(44, 44), UDim2.new(0, 36, 0, 336), 24, "nav")
local targetNext = pixelButton(upPanel, ">", UDim2.fromOffset(44, 44), UDim2.new(1, -36, 0, 336), 24, "nav")
local targetLabel = label(upPanel, {
	Position = UDim2.fromOffset(64, 316),
	Size = UDim2.new(1, -128, 0, 40),
	BackgroundTransparency = 0,
	BackgroundColor3 = C.SLOT,
	BorderSizePixel = 0,
	TextSize = 16,
	Text = "",
})

-- sell button
local sellButton = pixelButton(upPanel, "SELL", UDim2.new(1, -28, 0, 50), UDim2.new(0.5, 0, 0, 396), 22, "danger")

-- under the gear: the view lock (the map can't be dragged or zoomed, so a tap can't move it by
-- accident), then zoom buttons for touch screens (pinching zooms too; a mouse has its wheel)
do
	local function sideButton(row, icon)
		local b = UIKit.iconButton(hudGui, icon, UDim2.fromOffset(48, 48), UDim2.new(1, -(SHOP_W + 36), 0, 36 + 58 * row), "neutral", 3, GOLD)
		b.Name = "RailButton"
		return b
	end
	local locked = false
	local lockButton = sideButton(1, "Unlock")
	-- hide / show the unit shop (more map to see); the shop's Hidden attribute, applied with the insets below
	local hideButton = sideButton(2, "Arrow")
	hideButton.MouseButton1Click:Connect(function()
		shop:SetAttribute("Hidden", not shop:GetAttribute("Hidden"))
	end)
	shop:GetAttributeChangedSignal("Hidden"):Connect(function()
		local icon = hideButton:FindFirstChild("ButtonIcon")
		if icon then icon.Rotation = shop:GetAttribute("Hidden") and 180 or 0 end -- points the way the shop will go
	end)
	local zoomButtons = {}
	for i, step in ipairs({ 1, -1 }) do
		local b = sideButton(2 + i, step > 0 and "Plus" or "Minus")
		b.Visible = UserInputService.TouchEnabled
		b.MouseButton1Click:Connect(function() WorldView.zoom(step) end)
		table.insert(zoomButtons, b)
	end
	lockButton.MouseButton1Click:Connect(function()
		locked = not locked
		WorldView.setViewLocked(locked)
		UIKit.setIcon(lockButton, locked and "Lock" or "Unlock", 3)
		setButtonColor(lockButton, locked and "primary" or "neutral")
		for _, b in ipairs(zoomButtons) do setButtonColor(b, locked and "disabled" or "neutral") end
	end)
end

-- party (2+ players): one row per player under the cash, "P1  NAME" in that player's colour. It stays
-- inside the top strip the map already keeps clear (WorldView's top inset), so it covers none of the map.
do
	local MAX_ROWS = 4
	local party = make("Frame", {
		Position = UDim2.fromOffset(16, 64), Size = UDim2.fromOffset(236, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, hudGui)
	make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, party)
	local conns = {}
	local function refreshParty()
		for _, c in ipairs(conns) do c:Disconnect() end
		table.clear(conns)
		for _, child in ipairs(party:GetChildren()) do
			if not child:IsA("UIListLayout") then child:Destroy() end
		end
		local everyone = Players:GetPlayers()
		party.Visible = #everyone > 1
		for i, p in ipairs(everyone) do
			if i > MAX_ROWS then
				label(party, {
					LayoutOrder = i, Size = UDim2.new(1, 0, 0, 20), Text = ("+%d MORE"):format(#everyone - MAX_ROWS),
					TextSize = 14, TextColor3 = TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left,
				})
				break
			end
			local color = Config.PlayerColors[p:GetAttribute("PlayerColor") or 0] or WHITE
			local row = make("Frame", {
				LayoutOrder = i, Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = PANEL_EDGE, BackgroundTransparency = 0.15, BorderSizePixel = 0,
			}, party)
			local tag = make("Frame", { Size = UDim2.new(0, 34, 1, 0), BackgroundColor3 = color, BorderSizePixel = 0 }, row)
			label(tag, { Size = UDim2.fromScale(1, 1), Text = "P" .. i, TextSize = 16 })
			label(row, {
				Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -48, 1, 0),
				Text = string.upper(p.DisplayName) .. (p == player and "  (YOU)" or ""), TextSize = 16, TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			table.insert(conns, p:GetAttributeChangedSignal("PlayerColor"):Connect(refreshParty))
		end
	end
	Players.PlayerAdded:Connect(refreshParty)
	Players.PlayerRemoving:Connect(function() task.defer(refreshParty) end)
	refreshParty()
end

-- Small screens: the whole HUD shrinks to fit (see scaledRoot), and the map keeps clear of the unit shop
-- and the rail next to it. A hidden shop slides out to the right; the rail moves to the screen's edge.
do
	local RAIL_W = 66
	local hudScale = 1
	gearButton.Name = "RailButton"
	-- the strip above the shop and the rail, under the Roblox top bar (the HUD starts below it), so no
	-- bare corner shows there
	local corner = make("Frame", {
		Name = "ShopCorner", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
		BackgroundColor3 = PANEL_EDGE, BorderSizePixel = 0, ZIndex = 20,
	}, worldGui)
	local root
	local function applyRight()
		if not root then return end
		local hidden = shop:GetAttribute("Hidden") == true
		local right = hidden and 0 or SHOP_W
		shop.Visible = not hidden
		for _, child in ipairs(root:GetChildren()) do
			if child.Name == "Rail" then
				child.Position = UDim2.new(1, -right, 0, 0)
			elseif child.Name == "RailButton" then
				child.Position = UDim2.new(1, -(right + 36), 0, child.Position.Y.Offset)
			end
		end
		WorldView.setInsets((right + RAIL_W) * hudScale, 176 * hudScale, 156 * hudScale)
		corner.Size = UDim2.fromOffset((right + RAIL_W) * hudScale, game:GetService("GuiService"):GetGuiInset().Y)
	end
	root = scaledRoot(hudGui, function(s)
		hudScale = s
		applyRight()
	end)
	for _, child in ipairs(hudGui:GetChildren()) do
		if child ~= root then child.Parent = root end
	end
	shop:GetAttributeChangedSignal("Hidden"):Connect(applyRight)
	hudGui:GetPropertyChangedSignal("Enabled"):Connect(function() corner.Visible = hudGui.Enabled end)
	corner.Visible = hudGui.Enabled
	applyRight()
end

local function statText(name, cur, nxt, fn)
	if nxt ~= nil and nxt ~= cur then
		return ("%s  %s  <font color='#7CFF7C'>&gt;  %s</font>"):format(name, fn(cur), fn(nxt))
	end
	return ("%s  %s"):format(name, fn(cur))
end
local function fmtNum(v) return (("%.1f"):format(v):gsub("%.0$", "")) end

local function sameAbility(a, b)
	if a == nil or b == nil then return a == b end
	return a.Kind == b.Kind and a.Dps == b.Dps and a.Pct == b.Pct and a.Duration == b.Duration
end

local function refreshUpgradePanel()
	if not selectedTower or not selectedTower.Parent then
		upPanel.Visible = false
		return
	end
	local unitName = selectedTower:GetAttribute("UnitName")
	local level = selectedTower:GetAttribute("Level") or 1
	local unitLevel = selectedTower:GetAttribute("UnitLevel") or 1
	local mods = Config.ModsOfModel(selectedTower) -- trait + artifact of this copy
	local cur = Config.ScaledStats(unitName, level, unitLevel, mods)
	if not cur then return end
	local nxt = Config.ScaledStats(unitName, level + 1, unitLevel, mods)

	upPanel.Visible = true
	upTitle.Text = Config.DisplayName(unitName)
	local maxLevel = Config.MaxLevel(unitName)
	local trait = Config.Traits[selectedTower:GetAttribute("Trait") or ""]
	upLevel.Text = ("<font color='#BEC8E0'>LV %d</font>    %s%s"):format(unitLevel,
		level >= maxLevel and "<font color='#FFD054'>UPGRADES MAXED</font>" or ("UP %d / %d"):format(level, maxLevel),
		trait and ("    <font color='#%s'>%s</font>"):format((Config.TraitTierColors[trait.Tier] or WHITE):ToHex(), string.upper(trait.Name)) or "")
	local function seconds(v)
		local txt = ("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", "")
		return txt .. "s"
	end
	-- the three stat rows depend on what the unit does (Config.UnitTypes)
	local kind = Config.UnitType(unitName)
	local icons = ({ Farm = { "Cash", "", "" }, Buffer = { "Star", "Target", "" }, Summoner = { "Sword", "Clock", "" }, Wipe = { "Skull", "Target", "Clock" } })[kind]
		or { "Sword", "Target", "Bolt" }
	for i, row in ipairs({ rowDamage, rowRange, rowSpeed }) do row:SetAttribute("Icon", icons[i]) end
	if kind == "Farm" then
		rowDamage.Text = statText("INCOME", cur.Income, nxt and nxt.Income, function(v) return "$" .. fmt(v) end)
		rowRange.Text = "PAID WHEN EACH WAVE ENDS"
		rowSpeed.Text = ""
	elseif kind == "Buffer" then
		local pct = function(v) return ("+%d%%"):format(math.floor(v * 100 + 0.5)) end
		rowDamage.Text = statText("BUFF  ", cur.Buff, nxt and nxt.Buff, pct)
		rowRange.Text = statText("RANGE ", cur.Range, nxt and nxt.Range, fmtNum)
		rowSpeed.Text = "DAMAGE OF UNITS IN RANGE"
	elseif kind == "Summoner" then
		rowDamage.Text = statText("PUPPET", cur.Damage, nxt and nxt.Damage, function(v) return fmtNum(v) .. " HP" end)
		rowRange.Text = statText("EVERY ", cur.Cooldown, nxt and nxt.Cooldown, seconds)
		rowSpeed.Text = "HITS GROUND AND AIR"
	elseif kind == "Wipe" then
		rowDamage.Text = "KILLS EVERY ENEMY"
		rowRange.Text = "RANGE  WHOLE MAP"
		rowSpeed.Text = statText("EVERY ", cur.Cooldown, nxt and nxt.Cooldown, seconds)
	else
		rowDamage.Text = statText("DAMAGE", cur.Damage, nxt and nxt.Damage, fmtNum)
		rowRange.Text = statText("RANGE ", cur.Range, nxt and nxt.Range, fmtNum)
		rowSpeed.Text = statText("SPA   ", cur.Cooldown, nxt and nxt.Cooldown, seconds)
	end

	-- ability: "NEXT: ..." when the next upgrade adds or changes one, otherwise the current one
	-- (the attack shape isn't written here: the area indicator on the map shows it)
	if nxt and nxt.Ability and not sameAbility(cur.Ability, nxt.Ability) then
		abilityLabel.Text = "NEXT: " .. Config.DescribeAbility(nxt.Ability)
		abilityLabel.TextColor3 = GREEN
	elseif cur.Ability then
		abilityLabel.Text = Config.DescribeAbility(cur.Ability)
		abilityLabel.TextColor3 = ABILITY_COLORS[cur.Ability.Kind] or WHITE
	else
		abilityLabel.Text = ""
	end

	-- a Flower Mage (Buffer) nearby: its bonus on its own line
	local buff = not kind and selectedTower:GetAttribute("Buff") or 0
	buffLabel.Text = buff > 0 and ("BUFFED: +%d%% DAMAGE"):format(math.floor(buff * 100 + 0.5)) or ""

	local mine = selectedTower:GetAttribute("OwnerId") == player.UserId

	-- targeting (only for units that shoot) + sell info
	local shoots = kind == nil
	targetPrev.Visible, targetNext.Visible, targetLabel.Visible = shoots, shoots, shoots
	local mode = selectedTower:GetAttribute("Targeting") or "First"
	targetLabel.Text = "TARGET: " .. string.upper(mode)
	targetLabel.TextColor3 = (mode == "None") and RED or WHITE
	local spent = selectedTower:GetAttribute("Spent") or 0
	sellButton.Text = mine and ("SELL  $" .. fmt(math.floor(spent * Config.SellRefund))) or "SELL  (NOT YOURS)"
	setButtonColor(sellButton, mine and "danger" or "disabled")

	upName.TextColor3 = GOLD
	if not nxt and mine then
		upName.Text = "FULLY UPGRADED!"
		upButton.Text = "MAX LEVEL"
		setButtonColor(upButton, "disabled")
		setButtonColor(upMaxButton, "disabled")
	elseif not mine then
		local owner = Players:GetPlayerByUserId(selectedTower:GetAttribute("OwnerId") or 0)
		upName.Text = "Belongs to " .. (owner and owner.DisplayName or "a player who left")
		local colorIndex = owner and owner:GetAttribute("PlayerColor")
		if colorIndex and Config.PlayerColors[colorIndex] then upName.TextColor3 = Config.PlayerColors[colorIndex] end
		upButton.Text = "LOCKED"
		setButtonColor(upButton, "disabled")
		setButtonColor(upMaxButton, "disabled")
	else
		upName.Text = "NEXT: " .. string.upper(nxt.Name)
		upButton.Text = "UPGRADE  $" .. fmt(nxt.Cost)
		local affordable = (player:GetAttribute("Money") or 0) >= nxt.Cost
		setButtonColor(upButton, affordable and "confirm" or "disabled")
		setButtonColor(upMaxButton, affordable and "confirm" or "disabled")
	end
end

local function deselectTower()
	for _, c in ipairs(towerConns) do c:Disconnect() end
	table.clear(towerConns)
	selectedTower = nil
	WorldView.setSelected(nil)
	upPanel.Visible = false
end

local function selectTower(model)
	if selectedTower == model then return end
	deselectTower()
	selectedTower = model
	WorldView.setSelected(model)
	for _, attr in ipairs({ "Level", "Targeting", "Spent", "Buff" }) do
		table.insert(towerConns, model:GetAttributeChangedSignal(attr):Connect(refreshUpgradePanel))
	end
	table.insert(towerConns, model.AncestryChanged:Connect(function(_, parent)
		if not parent and selectedTower == model then deselectTower() end
	end))
	refreshUpgradePanel()
end

-- all = true: REFINE MAX (buy as many levels as you can afford)
local upgrading = false
local function tryUpgrade(all)
	if not selectedTower or upgrading then return end
	upgrading = true
	local ok, success, reason = pcall(function()
		return Remote.UpgradeTower:InvokeServer(selectedTower, all == true)
	end)
	upgrading = false
	if ok and not success then notify(reason or "Cannot upgrade") end
end
upButton.MouseButton1Click:Connect(function() tryUpgrade(false) end)
upMaxButton.MouseButton1Click:Connect(function() tryUpgrade(true) end)
upClose.MouseButton1Click:Connect(deselectTower)

-- sell (returns half of everything spent on the unit)
local selling = false
sellButton.MouseButton1Click:Connect(function()
	if not selectedTower or selling then return end
	local model = selectedTower
	selling = true
	local ok, success, result = pcall(function()
		return Remote.SellTower:InvokeServer(model)
	end)
	selling = false
	if ok and not success then notify(result or "Cannot sell") end
end)

-- targeting mode arrows
local function cycleTarget(step)
	if not selectedTower then return end
	local modes = Config.TargetModes
	local current = selectedTower:GetAttribute("Targeting") or "First"
	local idx = table.find(modes, current) or 1
	idx = (idx - 1 + step) % #modes + 1
	Remote.SetTargeting:FireServer(selectedTower, modes[idx])
end
targetPrev.MouseButton1Click:Connect(function() cycleTarget(-1) end)
targetNext.MouseButton1Click:Connect(function() cycleTarget(1) end)

-- ===== Shop cards (with a pixel-art portrait) =====
-- how many of each unit I have on the map: { [unitName] = n }
local function myPlaced()
	local byUnit = {}
	for _, m in ipairs(towersFolder:GetChildren()) do
		local n = m:GetAttribute("UnitName")
		if n and m:GetAttribute("OwnerId") == player.UserId then
			byUnit[n] = (byUnit[n] or 0) + 1
		end
	end
	return byUnit
end

local function refreshCards()
	local money = player:GetAttribute("Money") or 0
	local byUnit = myPlaced()
	for slot, card in pairs(cards) do
		local unit = Config.Units[card.Name]
		local limit = Config.PlaceLimit(card.Name)
		local usable = money >= unit.Cost and (byUnit[card.Name] or 0) < limit
		card.Cost.Text = ("$%s  %d/%d"):format(fmt(unit.Cost), byUnit[card.Name] or 0, limit)
		card.Cost.TextColor3 = usable and GOLD or RED
		card.Button.BackgroundColor3 = usable and C.SLOT or PANEL_EDGE
		-- outline: the rarity colour, white and thicker while this card is the one being placed
		card.Stroke.Color = (selectedSlot == slot) and WHITE or card.Rarity
		card.Stroke.Thickness = (selectedSlot == slot) and 4 or 3
	end
end
towersFolder.ChildAdded:Connect(function() refreshCards() end)
towersFolder.ChildRemoved:Connect(function() refreshCards() end)

-- Touch screens: a tap on the map moves the preview of the unit there, PLACE (placeBar) puts it
-- down. aim = screen position of that tap (nil until the player taps).
local touch = { aim = nil }
function touch.active()
	-- a phone has no mouse; a touch laptop goes by what was used last
	return UserInputService:GetLastInputType() == Enum.UserInputType.Touch
		or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled)
end

local function updateHint()
	local prep = currentState() == "Playing" and workspace:GetAttribute("Phase") == "Prep"
	placeBar.Frame.Visible = selectedUnit ~= nil
	placeBar.Place.Visible = touch.active()
	-- above the prep panel while it is shown
	placeBar.Frame.Position = UDim2.new(0.5, -SHOP_W / 2, 1, prep and -146 or -16)
	if currentState() == "Playing" and not player:GetAttribute("InMatch") then
		hint.Text = "SPECTATING  -  you join the match at the next round"
		hint.Visible = true
	elseif selectedUnit then
		hint.Text = touch.active() and "Tap the map to choose a spot   -   then press PLACE"
			or "Click to place   -   Right-click or Q to cancel"
		hint.Visible = true
	elseif prep then
		hint.Text = touch.active() and "Place your units before the match begins!   (Drag: move map   Pinch: zoom)"
			or "Place your units before the match begins!   (Right-drag / WASD: move map   C: center)"
		hint.Visible = true
	else
		hint.Visible = false
	end
end

-- slot = loadout slot to place from (nil = stop placing)
local function selectUnit(slot)
	selectedUnit, selectedUid, selectedSlot = nil, nil, nil
	touch.aim = nil
	WorldView.clearGhost()
	local unit = slot and slotUnit(slot)
	if unit and currentState() == "Playing" and Config.Units[unit.Name] then
		deselectTower()
		selectedUnit, selectedUid, selectedSlot = unit.Name, unit.Id, slot
		WorldView.setGhost(unit.Name, unit.Level, Config.UnitMods(unit, profile.Artifacts))
	end
	updateHint()
	refreshCards()
end
placeBar.Cancel.MouseButton1Click:Connect(function() selectUnit(nil) end)
UserInputService.LastInputTypeChanged:Connect(updateHint) -- mouse or touch wording

local function makePortrait(parent, name)
	local box = make("Frame", {
		Size = UDim2.new(1, -10, 0, 84),
		Position = UDim2.fromOffset(5, 6),
		BackgroundColor3 = rgb(116, 184, 94),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, parent)
	make("UIStroke", { Color = PANEL_EDGE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	make("Frame", { Position = UDim2.new(0, 0, 1, -22), Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = rgb(98, 168, 76), BorderSizePixel = 0 }, box)
	local w, h = PixelArt.size(name)
	local scale = math.min(4, math.floor(80 / h)) -- taller sprites shrink to fit the 84 px box
	local holder = make("Frame", {
		Position = UDim2.new(0.5, -(w * scale) / 2, 0.5, -(h * scale) / 2 - 2),
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
	}, box)
	local scaler = make("Frame", { Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }, holder)
	make("UIScale", { Scale = scale }, scaler)
	local sprite = PixelArt.sprite(name)
	sprite.Parent = scaler
end

-- One shop card per filled loadout slot ([1]-[6] = hotkeys). Rebuilt when the loadout changes.
local emptyShopLabel = label(list, {
	LayoutOrder = 99,
	Size = UDim2.new(1, 0, 0, 80),
	Text = "No units equipped.\nOpen the INVENTORY\nfrom the main menu.",
	TextSize = 16,
	TextWrapped = true,
	TextColor3 = TEXT_DIM,
	Visible = false,
})
local shopSignature = nil

local function rebuildShop()
	local parts = {}
	for slot = 1, Config.LoadoutSlots do
		local u = slotUnit(slot)
		table.insert(parts, u and table.concat({ u.Id, u.Level, u.Trait or "", u.Artifact or "" }, ":") or "-")
	end
	local signature = table.concat(parts, ",")
	if signature == shopSignature then
		refreshCards()
		return
	end
	shopSignature = signature
	if selectedSlot then selectUnit(nil) end
	for _, c in pairs(cards) do c.Button:Destroy() end
	table.clear(cards)

	for slot = 1, Config.LoadoutSlots do
		local u = slotUnit(slot)
		if u and Config.Units[u.Name] then
			local name = u.Name
			local unit = Config.Units[name]
			local stats = Config.ScaledStats(name, 1, u.Level, Config.UnitMods(u, profile.Artifacts))
			local card = make("TextButton", {
				Name = name,
				LayoutOrder = slot,
				Size = UDim2.new(1, 0, 0, 190),
				BackgroundColor3 = C.SLOT,
				BorderSizePixel = 0,
				Text = "",
				AutoButtonColor = false,
			}, list)
			local rarityColor = Config.RarityOf(name).Color
			local stroke = make("UIStroke", { Color = rarityColor, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
			makePortrait(card, name)
			-- the key that picks this card (1-6), in a small dark box on the portrait's corner
			local key = make("Frame", { Position = UDim2.fromOffset(8, 9), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = PANEL_EDGE, BorderSizePixel = 0, ZIndex = 3 }, card)
			label(key, { Size = UDim2.fromScale(1, 1), Text = tostring(slot), TextSize = 16, ZIndex = 3 })
			do
				-- the unit's role (#63): GROUND / AIR / HYBRID, or FARM / SUPPORT / SUMMON
				local role, roleColor = Config.RoleOf(name)
				label(card, {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -8, 0, 8),
					Size = UDim2.fromOffset(84, 18),
					Text = role,
					TextSize = 14,
					TextColor3 = roleColor,
					TextXAlignment = Enum.TextXAlignment.Right,
					ZIndex = 3,
				})
			end
			-- the account level sits on the portrait; the name and the stat line shrink to fit the card
			label(card, {
				Position = UDim2.fromOffset(9, 70),
				Size = UDim2.fromOffset(44, 16),
				Text = "LV" .. u.Level,
				TextSize = 14,
				TextColor3 = GOLD,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 3,
			})
			local nameLabel = label(card, {
				Position = UDim2.fromOffset(6, 94),
				Size = UDim2.new(1, -12, 0, 26),
				Text = Config.DisplayName(name),
				TextScaled = true,
				TextColor3 = Config.RarityOf(name).Color,
			})
			make("UITextSizeConstraint", { MaxTextSize = 22 }, nameLabel)
			local c = nameLabel.TextColor3
			if c.R + c.G + c.B < 0.6 then nameLabel.TextStrokeColor3 = rgb(200, 204, 220) end -- dark rarity (Secret): light outline
			local statLabel = label(card, {
				Position = UDim2.fromOffset(6, 122),
				Size = UDim2.new(1, -12, 0, 18),
				Text = Config.UnitSummary(name, stats),
				TextScaled = true,
				TextColor3 = TEXT_DIM,
			})
			make("UITextSizeConstraint", { MaxTextSize = 14 }, statLabel)
			local costLabel = label(card, {
				Position = UDim2.fromOffset(0, 146),
				Size = UDim2.new(1, 0, 0, 30),
				Text = "$" .. fmt(unit.Cost),
				TextSize = 24,
				TextColor3 = GOLD,
			})
			cards[slot] = { Cost = costLabel, Stroke = stroke, Button = card, Name = name, Rarity = rarityColor }
			card.MouseButton1Click:Connect(function()
				if selectedSlot == slot then selectUnit(nil) else selectUnit(slot) end
			end)
		end
	end
	emptyShopLabel.Visible = next(cards) == nil
	refreshCards()
end

-- =====================================================================
--  POPUPS: settings + stage clear / failed
-- =====================================================================
local popupGui = make("ScreenGui", {
	Name = "TDPopupGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 20,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

-- stage clear / stage failed popup
local overlay = make("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	Visible = false,
}, popupGui)
local resultPanel = pixelPanel(overlay, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(560, 560),
})
local resultScale = make("UIScale", { Scale = 1 }, resultPanel)

-- the big lettering: blue CLEAR when the stage is won, red GAME OVER on a dark plate when it's lost
local resultBanner = make("Frame", {
	Position = UDim2.fromOffset(16, 14),
	Size = UDim2.new(1, -32, 0, 92),
	BackgroundColor3 = PANEL_EDGE,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
}, resultPanel)
local resultTitle = label(resultBanner, {
	Position = UDim2.fromOffset(12, 6),
	Size = UDim2.new(1, -24, 1, -18),
	TextScaled = true,
	TextStrokeTransparency = 1,
	Text = "",
	ZIndex = 3,
})
make("UITextSizeConstraint", { MaxTextSize = 72 }, resultTitle)
do
	-- a thick pixel outline and a drop shadow: copies of the title in the outline colour, nudged around it
	for _, o in ipairs({ { -4, 0 }, { 4, 0 }, { 0, -4 }, { 0, 4 }, { -4, -4 }, { 4, -4 }, { -4, 4 }, { 4, 4 }, { 0, 8 } }) do
		local copy = label(resultBanner, {
			Position = UDim2.fromOffset(12 + o[1], 6 + o[2]), Size = resultTitle.Size, TextScaled = true,
			TextColor3 = PANEL_EDGE, TextStrokeTransparency = 1, Text = "", ZIndex = 2,
		})
		make("UITextSizeConstraint", { MaxTextSize = 72 }, copy)
		resultTitle:GetPropertyChangedSignal("Text"):Connect(function() copy.Text = resultTitle.Text end)
	end
end
local resultSub = label(resultPanel, {
	Position = UDim2.fromOffset(0, 112),
	Size = UDim2.new(1, 0, 0, 28),
	TextSize = 20,
	TextColor3 = TEXT_DIM,
	Text = "",
})

-- one result line: an icon, its name and the value on the right, in a dark slot
local function resultRow(y, name, icon)
	local row = UIKit.slot(resultPanel, { Position = UDim2.fromOffset(40, y), Size = UDim2.new(1, -80, 0, 38) })
	local i = MenuKit.icon(icon, 3)
	i.AnchorPoint = Vector2.new(0, 0.5)
	i.Position = UDim2.new(0, 10, 0.5, 0)
	i.Parent = row
	label(row, {
		Position = UDim2.fromOffset(46, 0),
		Size = UDim2.new(0.5, -46, 1, 0),
		Text = name,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	return label(row, {
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.new(0.5, -14, 1, 0),
		Text = "",
		TextSize = 24,
		TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
end
local rowRound = resultRow(150, "ROUND REACHED", "Star")
local rowTime = resultRow(196, "TIME", "Clock")
local rowLives = resultRow(242, "LIVES LEFT", "Heart")
-- the rewards: a title, icon + amount chips, then a line for XP and level ups
local rewardsBox = make("Frame", {
	Position = UDim2.fromOffset(40, 290),
	Size = UDim2.new(1, -80, 0, 176),
	BackgroundTransparency = 1,
}, resultPanel)
make("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, rewardsBox)
local lastRewards = nil
local function showRewards(r)
	for _, child in ipairs(rewardsBox:GetChildren()) do
		if not child:IsA("UIListLayout") then child:Destroy() end
	end
	if not r then return end
	local chips = {} -- { icon, text, colour }
	if r.Gems and r.Gems > 0 then table.insert(chips, { "Gem", "+" .. fmt(r.Gems), C.GEMS }) end
	for _, key in ipairs(Config.MaterialOrder) do
		local n = r.Materials and r.Materials[key]
		if n and n > 0 then table.insert(chips, { key, "+" .. fmt(n), Config.Materials[key].Color }) end
	end
	for _, a in ipairs(r.Artifacts or {}) do -- artifacts that dropped (#21)
		table.insert(chips, { "Ring", ("%s %s"):format(string.upper(a.Rarity), Config.DescribeMods({ [a.Stat] = a.Value })), GOLD })
	end
	for _, name in ipairs(r.Units or {}) do -- units the stage dropped (#25)
		table.insert(chips, { "Star", "NEW UNIT: " .. string.upper(Config.DisplayName(name)), GOLD })
	end
	label(rewardsBox, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 26), Text = #chips == 0 and "NO REWARDS" or "REWARDS", TextSize = 22, TextColor3 = GOLD })
	if #chips > 0 then
		local grid = make("Frame", { LayoutOrder = 2, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, rewardsBox)
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, Wraps = true, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
		}, grid)
		for i, chip in ipairs(chips) do
			local f = make("Frame", {
				LayoutOrder = i, Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = PANEL_EDGE, BorderSizePixel = 0,
			}, grid)
			make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 8) }, f)
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
			}, f)
			local icon = MenuKit.icon(chip[1], 3)
			icon.LayoutOrder = 1
			icon.Parent = f
			label(f, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28), Text = chip[2], TextSize = 18, TextColor3 = chip[3] })
		end
	end
	local extra = {}
	if r.UnitXP and r.UnitXP > 0 then
		table.insert(extra, "+" .. fmt(r.UnitXP) .. " XP to every equipped unit")
	end
	if r.LevelUps and #r.LevelUps > 0 then
		local ups = {}
		for _, up in ipairs(r.LevelUps) do
			table.insert(ups, ("%s LV%d"):format(Config.DisplayName(up.Name), up.Level))
		end
		table.insert(extra, "LEVEL UP: " .. table.concat(ups, ", "))
	end
	if #extra > 0 then
		label(rewardsBox, {
			LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 44), Text = table.concat(extra, "\n"), TextSize = 16,
			TextWrapped = true, TextColor3 = TEXT_DIM,
		})
	end
end

local retryButton = pixelButton(resultPanel, "RETRY", UDim2.fromOffset(250, 64), UDim2.new(0.5, -135, 1, -50), 30, "primary")
UIKit.setIcon(retryButton, "Retry", 3, UITheme.roles.primary.Text, true)
local menuButton = pixelButton(resultPanel, "MAIN MENU", UDim2.fromOffset(250, 64), UDim2.new(0.5, 135, 1, -50), 26, "nav")

local function formatClock(sec)
	sec = math.max(0, math.floor(sec))
	if sec >= 3600 then
		return ("%d:%02d:%02d"):format(math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60)
	end
	return ("%02d:%02d"):format(math.floor(sec / 60), sec % 60)
end

local resultShown = false
local function showResult(state)
	local show = state == "GameOver" or state == "Victory"
	overlay.Visible = show
	if not show then
		resultShown = false
		return
	end
	local won = state == "Victory"
	local reason = workspace:GetAttribute("EndReason")
	resultTitle.Text = won and "CLEAR" or "GAME OVER"
	resultTitle.TextColor3 = won and C.CLEAR or C.GAME_OVER
	resultBanner.BackgroundTransparency = won and 1 or 0
	if won then
		resultSub.Text = ("All %d rounds survived!"):format(workspace:GetAttribute("TotalRounds") or 0)
	elseif reason == "Surrender" then
		resultSub.Text = "You surrendered."
	else
		resultSub.Text = "The enemies broke through!"
	end
	local totalRounds = workspace:GetAttribute("TotalRounds") or 0
	rowRound.Text = totalRounds > 0 and ("%d / %d"):format(workspace:GetAttribute("Round") or 0, totalRounds)
		or tostring(workspace:GetAttribute("Round") or 0)
	rowTime.Text = formatClock(workspace:GetAttribute("StageTime") or 0)
	rowLives.Text = fmt(workspace:GetAttribute("Lives") or 0)
	if not resultShown then
		showRewards(lastRewards) -- later updates come through StageRewards
		resultShown = true
		local fit = screenFit(560, 560) -- smaller on small screens
		resultScale.Scale = 0.75 * fit
		TweenService:Create(resultScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
	end
end

-- settings
local settingsDim = make("TextButton", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
	Text = "",
	AutoButtonColor = false,
	Visible = false,
}, popupGui)
local settingsPanel = pixelPanel(settingsDim, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(440, 500),
})
make("UIScale", {}, settingsPanel) -- shrinks on small screens (openSettings)
UIKit.header(settingsPanel, "SETTINGS", { y = 6, icon = "Gear" })

local mainView = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, settingsPanel)
-- one row per setting: its name, a toggle on the right and a hint line under it (toggle.Hint)
local function settingRow(y, name)
	label(mainView, {
		Position = UDim2.fromOffset(24, y), Size = UDim2.new(1, -170, 0, 40), Text = name, TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local toggle = UIKit.toggle(mainView, UDim2.new(1, -136, 0, y), UDim2.fromOffset(112, 40), false)
	toggle.Hint = label(mainView, {
		Position = UDim2.fromOffset(24, y + 46), Size = UDim2.new(1, -48, 0, 20), Text = "", TextSize = 14,
		TextColor3 = TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left,
	})
	return toggle
end
-- AUTO SKIP shows MY choice (refreshHud); its hint explains what it does
local autoSkipButton = settingRow(86, "AUTO SKIP")
autoSkipButton.onChange = function(on) Remote.SetAutoSkip:FireServer(on) end
local healthBarsButton = settingRow(170, "ALWAYS SHOW HEALTH BARS")
local resumeButton = pixelButton(mainView, "RESUME", UDim2.fromOffset(300, 64), UDim2.new(0.5, 0, 0, 290), 30, "confirm")
UIKit.setIcon(resumeButton, "Play", 3, WHITE, true)
local surrenderButton = pixelButton(mainView, "SURRENDER", UDim2.fromOffset(300, 64), UDim2.new(0.5, 0, 0, 370), 26, "danger")
UIKit.setIcon(surrenderButton, "Skull", 3, nil, true)
label(mainView, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 414),
	Size = UDim2.new(1, -40, 0, 50),
	Text = "Surrender ends the stage and shows the game over screen.",
	TextSize = 16,
	TextWrapped = true,
	TextColor3 = TEXT_DIM,
})

local confirmView = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, settingsPanel)
label(confirmView, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 96),
	Size = UDim2.new(1, -50, 0, 90),
	Text = "Are you sure?\nYour progress will be lost.",
	TextSize = 26,
	TextWrapped = true,
})
local yesButton = pixelButton(confirmView, "YES, SURRENDER", UDim2.fromOffset(300, 60), UDim2.new(0.5, 0, 0, 230), 24, "danger")
local noButton = pixelButton(confirmView, "NO, KEEP PLAYING", UDim2.fromOffset(300, 60), UDim2.new(0.5, 0, 0, 304), 24, "confirm")

local alwaysHealthBars = false
local function refreshHealthBarsButton()
	healthBarsButton.set(alwaysHealthBars)
	healthBarsButton.Hint.Text = alwaysHealthBars and "Every health bar is always shown"
		or (touch.active() and "Off: tap an enemy to see its health" or "Off: hover an enemy to see its health")
end
refreshHealthBarsButton()
healthBarsButton.onChange = function(on)
	alwaysHealthBars = on
	WorldView.setAlwaysHealthBars(alwaysHealthBars)
	refreshHealthBarsButton()
	Remote.SetSetting:FireServer("AlwaysHealthBars", alwaysHealthBars) -- remembered between sessions
end

local function closeSettings()
	settingsDim.Visible = false
	mainView.Visible = true
	confirmView.Visible = false
end
local function openSettings()
	settingsPanel:FindFirstChildOfClass("UIScale").Scale = screenFit(440, 500)
	refreshHealthBarsButton() -- HOVER or TAP, depending on the last input
	mainView.Visible = true
	confirmView.Visible = false
	settingsDim.Visible = true
end

gearButton.MouseButton1Click:Connect(function()
	if settingsDim.Visible then closeSettings() else openSettings() end
end)
resumeButton.MouseButton1Click:Connect(closeSettings)
surrenderButton.MouseButton1Click:Connect(function()
	if not player:GetAttribute("InMatch") then return end
	if player:GetAttribute("VoteSurrender") then
		Remote.Surrender:FireServer() -- take the vote back
		return
	end
	mainView.Visible = false
	confirmView.Visible = true
end)
noButton.MouseButton1Click:Connect(closeSettings)
yesButton.MouseButton1Click:Connect(function()
	closeSettings()
	Remote.Surrender:FireServer()
end)

-- =====================================================================
--  Refresh + wiring
-- =====================================================================
local SPEED_COLORS = { -- button roles (UITheme.roles)
	[1] = "nav",
	[2] = "confirm",
	[3] = "primary",
}

local function refreshHud()
	cashValue.Text = "$" .. fmt(player:GetAttribute("Money") or 0)
	local round = workspace:GetAttribute("Round") or 0
	local totalRounds = workspace:GetAttribute("TotalRounds") or 0
	local lastRound = totalRounds > 0 and round >= totalRounds
	roundLabel.Text = totalRounds > 0 and ("ROUND %d / %d"):format(round, totalRounds) or ("ROUND %d"):format(round)
	local cd = workspace:GetAttribute("Countdown") or 0
	local prep = currentState() == "Playing" and workspace:GetAttribute("Phase") == "Prep"
	prepPanel.Visible = prep
	prepTitle.Text = "MATCH STARTS IN " .. (workspace:GetAttribute("PrepLeft") or 0)
	-- Auto Skip OFF: no timer while the wave spawns (shows "WAVE r  x/y"), then "NEXT ROUND IN n"
	local spawning = workspace:GetAttribute("WaveState") == "Spawning" and cd == 0
	countdownPlate.Visible = not prep and (cd > 0 or spawning or lastRound) and currentState() == "Playing"
	if round == 0 then
		countdownLabel.Text = "FIRST ROUND IN " .. cd
	elseif lastRound then
		countdownLabel.Text = "FINAL ROUND!"
	elseif spawning then
		countdownLabel.Text = ("WAVE %d   %d/%d"):format(round, workspace:GetAttribute("WaveSpawned") or 0, workspace:GetAttribute("WaveCount") or 0)
	else
		countdownLabel.Text = "NEXT ROUND IN " .. cd
	end
	-- votes: with more than one player the buttons show how many agree ("2/3")
	local voters = workspace:GetAttribute("Voters") or 1
	local multi = voters > 1
	local inMatch = player:GetAttribute("InMatch") == true
	local speed = workspace:GetAttribute("GameSpeed") or 1
	speedButton.Text = "SPEED  X" .. speed -- set by the host
	setButtonColor(speedButton, SPEED_COLORS[speed] or "nav")
	-- Auto Skip ON = this player skips every wave by themselves (once most of it is out);
	-- OFF = they press SKIP. The next round starts early once every player skips.
	local mineAuto = player:GetAttribute("VoteAutoSkip") == true
	autoSkipButton.set(mineAuto)
	autoSkipButton.Hint.Text = mineAuto and "You skip each wave once most of it is out"
		or "Press SKIP next to the round timer to move on"

	-- skip wave: for players with Auto Skip OFF (Auto Skip ON players skip by themselves and are counted)
	local myVoteSkip = player:GetAttribute("VoteSkip") == true
	skipWaveButton.Visible = currentState() == "Playing" and workspace:GetAttribute("Phase") == "Match"
		and inMatch and not mineAuto and round >= 1 and not lastRound
	skipWaveButton.Text = multi and ("SKIP %d/%d"):format(workspace:GetAttribute("SkipVotes") or 0, voters) or "SKIP"
	setButtonColor(skipWaveButton, myVoteSkip and "confirm" or "nav")

	-- surrender: everyone in the match has to agree (solo: at once)
	local myVoteSurrender = player:GetAttribute("VoteSurrender") == true
	if not inMatch then
		surrenderButton.Text = "SPECTATING"
	elseif not multi then
		surrenderButton.Text = "SURRENDER"
	else
		surrenderButton.Text = (myVoteSurrender and "CANCEL VOTE %d/%d" or "SURRENDER %d/%d")
			:format(workspace:GetAttribute("SurrenderVotes") or 0, voters)
	end
	setButtonColor(surrenderButton, (inMatch and not myVoteSurrender) and "danger" or "disabled")
	refreshCards()
	refreshUpgradePanel()
	updateHint()
	if overlay.Visible then showResult(currentState()) end
end


-- PLAY: mode > map > stage > lobby (PlayMenu module next to this script)
-- UI helpers shared with the menu modules next to this script (InventoryMenu, BannerMenu, PlayMenu, DailyMenu,
-- ShopMenu, TraitMenu, ArtifactMenu, CodesMenu, QuestMenu, IndexMenu): everything in UIKit (make, label, pixelButton, header, tabs...,
-- colors = UITheme.colors, theme = UITheme) plus the game's own objects
local uiKit = setmetatable({
	Config = Config, Remote = Remote, player = player, popupGui = popupGui, PixelArt = PixelArt,
}, { __index = UIKit })
-- INVENTORY: loadout, units, materials (InventoryMenu module next to this script, #77)
waitingFor = "the InventoryMenu module"
local inventoryMenu = require(script.Parent:WaitForChild("InventoryMenu")).init(uiKit, makePortrait)
inventoryButton.MouseButton1Click:Connect(inventoryMenu.open)

waitingFor = "the BannerMenu module"
local bannerMenu = require(script.Parent:WaitForChild("BannerMenu")).init(uiKit) -- the SUMMON screen
summonMenuButton.MouseButton1Click:Connect(function()
	bannerMenu.open()
end)

waitingFor = "the PlayMenu module"
local playMenu = require(script.Parent:WaitForChild("PlayMenu")).init(uiKit)

-- DAILY (#29), SHOP (#22), TRAIT ROLL (#20) and ARTIFACTS (#21): one module each, opened from a column of
-- buttons on the left of the main menu; QUESTS and INDEX on the right
waitingFor = "the main menu screens (DailyMenu, ShopMenu, TraitMenu, ArtifactMenu, CodesMenu, QuestMenu, IndexMenu)"
local menus = {
	Daily = require(script.Parent:WaitForChild("DailyMenu")).init(uiKit),
	Shop = require(script.Parent:WaitForChild("ShopMenu")).init(uiKit),
	Traits = require(script.Parent:WaitForChild("TraitMenu")).init(uiKit),
	Artifacts = require(script.Parent:WaitForChild("ArtifactMenu")).init(uiKit),
	Codes = require(script.Parent:WaitForChild("CodesMenu")).init(uiKit),
	Quests = require(script.Parent:WaitForChild("QuestMenu")).init(uiKit),
	Index = require(script.Parent:WaitForChild("IndexMenu")).init(uiKit),
}
menus.Shop.setSummonOpener(function(bannerId) bannerMenu.open(bannerId) end)
do
	local root = menu:FindFirstChild("Scaled") -- the main menu's scaled layer (see scaledRoot)
	-- each button (one style for both columns): its pixel icon in a slot, then its name: { text, menus key, icon }
	local entries = {
		{ "DAILY", "Daily", "Calendar" },
		{ "SHOP", "Shop", "Bag" },
		{ "TRAIT ROLL", "Traits", "Dice" },
		{ "ARTIFACTS", "Artifacts", "Ring" },
		{ "CODES", "Codes", "Ticket" },
		{ "QUESTS", "Quests", "Scroll", right = 1 }, -- right = its place in the right column
		{ "INDEX", "Index", "Book", right = 2 },
	}
	menuFx.badges = {} -- [menus key] = the "!" shown while that screen has something to claim
	for i, entry in ipairs(entries) do
		local b = pixelButton(root, "", UDim2.fromOffset(250, 54), entry.right and UDim2.new(1, -149, 0.28, (entry.right - 1) * 62) or UDim2.new(0, 149, 0.28, (i - 1) * 62), 22, "neutral")
		local iconSlot = UIKit.slot(b, { Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(40, 40) })
		local icon = MenuKit.icon(entry[3], 4)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Parent = iconSlot
		label(b, {
			Position = UDim2.fromOffset(58, 10), Size = UDim2.new(1, -68, 1, -24), Text = entry[1], TextSize = 22,
			TextColor3 = UITheme.roles.neutral.Text, TextXAlignment = Enum.TextXAlignment.Left,
		})
		b.MouseButton1Click:Connect(function() menus[entry[2]].open() end)
		if menus[entry[2]].isClaimable then
			-- a bobbing "!" while something can be claimed (menuFx.refreshBadges shows / hides it)
			local badge = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(26, 26),
				BackgroundColor3 = UITheme.roles.danger.Base, BorderSizePixel = 0, Visible = false, ZIndex = 3,
			}, b)
			UIKit.steppedOutline(badge, 2, WHITE)
			label(badge, { Size = UDim2.fromScale(1, 1), Text = "!", TextSize = 20, ZIndex = 3 })
			TweenService:Create(badge, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
				Position = UDim2.new(1, -4, 0, -2),
			}):Play()
			menuFx.badges[entry[2]] = badge
		end
	end
	function menuFx.refreshBadges()
		for key, badge in pairs(menuFx.badges) do badge.Visible = menus[key].isClaimable() end
	end
	-- the daily reward and the quests also change at midnight, without a profile update
	task.spawn(function()
		while true do
			task.wait(5)
			if menuGui.Enabled then menuFx.refreshBadges() end
		end
	end)

	-- Gems and Gold bars (top-right); + opens the SHOP on that currency's tab
	local _, gemsText = UIKit.currencyBar(menuCurrency, "Gem", UDim2.fromOffset(0, 0), UDim2.fromOffset(180, 40), C.GEMS,
		function() menus.Shop.open("Gems") end)
	local _, goldText = UIKit.currencyBar(menuCurrency, "Gold", UDim2.fromOffset(192, 0), UDim2.fromOffset(180, 40), Config.GoldColor,
		function() menus.Shop.open("Gold") end)
	function menuFx.setCurrency(p)
		gemsText.Text = fmt(p.Gems or 0)
		goldText.Text = fmt(p.Gold or 0)
	end
	-- VIP gamepass: a dark tag with a yellow outline, a crown and gold text, under the currencies
	local vipTag = make("Frame", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 1, 10), Size = UDim2.fromOffset(96, 30),
		BackgroundColor3 = PANEL_EDGE, BorderSizePixel = 0,
		Visible = player:GetAttribute("Pass_VIP") == true,
	}, menuCurrency)
	UIKit.steppedOutline(vipTag, 3, UITheme.roles.primary.Base)
	do
		local crown = MenuKit.icon("Crown", 3)
		crown.AnchorPoint = Vector2.new(0, 0.5)
		crown.Position = UDim2.new(0, 8, 0.5, 0)
		crown.Parent = vipTag
		label(vipTag, {
			Position = UDim2.fromOffset(38, 2), Size = UDim2.new(1, -44, 1, -4), Text = "VIP", TextSize = 22, TextColor3 = GOLD,
		})
	end
	player:GetAttributeChangedSignal("Pass_VIP"):Connect(function()
		vipTag.Visible = player:GetAttribute("Pass_VIP") == true
	end)

	-- the equipped units stand on the grass, three on each side, facing the middle, and bob a little
	local heroes = menu:FindFirstChild("Heroes")
	local SPOTS = { 0.07, 0.16, 0.25, 0.75, 0.84, 0.93 } -- where each loadout slot stands (share of the width)
	local shown = nil -- what is on screen now, so a profile update that changes nothing doesn't rebuild it
	function menuFx.refreshHeroes()
		local size = menu.AbsoluteSize
		local names = {}
		for slot = 1, #SPOTS do
			local unit = slotUnit(slot)
			names[slot] = (unit and Config.Units[unit.Name]) and unit.Name or ""
		end
		local key = table.concat(names, "|") .. ("|%dx%d"):format(size.X, size.Y)
		if key == shown then return end
		shown = key
		heroes:ClearAllChildren()
		if size.X < 10 then return end
		local height = math.clamp(size.Y * 0.16, 48, 120)
		for slot, name in ipairs(names) do
			if name ~= "" then
				local x = SPOTS[slot]
				local feet = (slot % 2 == 0) and 0.93 or 0.9
				local w, h = PixelArt.size(name)
				local px = height / h
				local holder = make("Frame", {
					AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, feet),
					Size = UDim2.fromOffset(w * px, h * px), BackgroundTransparency = 1,
				}, heroes)
				local scaler = make("Frame", { Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }, holder)
				make("UIScale", { Scale = px }, scaler)
				PixelArt.sprite(name, { flip = x > 0.5 }).Parent = scaler
				TweenService:Create(holder, TweenInfo.new(0.8 + slot * 0.09, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
					Position = UDim2.new(x, 0, feet, -5),
				}):Play()
			end
		end
	end
	menu:GetPropertyChangedSignal("AbsoluteSize"):Connect(menuFx.refreshHeroes)
end

waitingFor = "loading the UI"

-- saved data from the server
local function applyProfile(p)
	profile = p
	if alwaysHealthBars ~= p.Settings.AlwaysHealthBars then
		alwaysHealthBars = p.Settings.AlwaysHealthBars
		WorldView.setAlwaysHealthBars(alwaysHealthBars)
		refreshHealthBarsButton()
	end
	menuFx.setCurrency(p)
	menuFx.refreshHeroes()
	playMenu.setProfile(p)
	bannerMenu.setProfile(p)
	for _, m in pairs(menus) do m.setProfile(p) end
	menuFx.refreshBadges()
	-- the daily reward pops up the first time the player is in the main menu on a day it's still unclaimed
	-- (and when it doesn't, the Starter Pack offer for players who have cleared their first stage)
	if currentState() == "Menu" and not IS_MATCH_PLACE then
		menus.Daily.openIfClaimable()
		if not menus.Daily.isOpen() then menus.Shop.offerStarter() end
	end
	rebuildShop()
	inventoryMenu.setProfile(p)
end
Remote.ProfileUpdated.OnClientEvent:Connect(applyProfile)
task.spawn(function()
	local p = Remote.GetProfile:InvokeServer()
	if p then applyProfile(p) end
end)

Remote.StageRewards.OnClientEvent:Connect(function(rewards)
	lastRewards = rewards
	if overlay.Visible then showRewards(rewards) end
end)

-- Match place: there is no main menu. Until the stage starts, show a waiting screen.
local function buildWaitingScreen()
	local gui = make("ScreenGui", { Name = "TDWaitingGui", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 3, Enabled = false }, playerGui)
	local back = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.SLOT, BorderSizePixel = 0 }, gui)
	local root = scaledRoot(back)
	local panel = pixelPanel(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 240) })
	UIKit.header(panel, "GETTING READY", { y = 6 })
	label(panel, {
		Position = UDim2.fromOffset(24, 80), Size = UDim2.new(1, -48, 0, 30),
		Text = "Waiting for the rest of your lobby", TextSize = 20, TextColor3 = TEXT_DIM,
	})
	-- the segments fill up and start again while we wait (there is no real progress to show)
	local SEGMENTS = 14
	local bar = UIKit.loadingBar(panel, UDim2.fromOffset(40, 140), UDim2.new(1, -80, 0, 40), SEGMENTS, GOLD)
	task.spawn(function()
		local lit = 0
		while gui.Parent do
			if gui.Enabled then
				lit = lit % SEGMENTS + 1
				bar.set(lit / SEGMENTS)
			end
			task.wait(0.15)
		end
	end)
	return gui
end
local waitingGui = buildWaitingScreen()

local function refreshState()
	local state = currentState()
	menuGui.Enabled = state == "Menu" and not IS_MATCH_PLACE
	-- Roblox's chat window sits over the main menu's left column and takes its clicks: hide it there
	pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, not menuGui.Enabled) end)
	waitingGui.Enabled = state == "Menu" and IS_MATCH_PLACE
	hudGui.Enabled = state ~= "Menu"
	if state ~= "Menu" then inventoryMenu.close() end
	playMenu.onState(state)
	if state ~= "Menu" then
		bannerMenu.close()
		for _, m in pairs(menus) do m.close() end
	end
	if state == "Playing" then lastRewards = nil end
	showResult(state)
	if state ~= "Playing" then
		selectUnit(nil)
		deselectTower()
		closeSettings()
	end
	refreshHud()
end

workspace:GetAttributeChangedSignal("State"):Connect(refreshState)
for _, attr in ipairs({ "Lives", "Round", "TotalRounds", "Countdown", "GameSpeed", "Phase", "PrepLeft", "EndReason", "WaveState", "WaveSpawned", "WaveCount",
	"Voters", "SkipVotes", "SurrenderVotes" }) do
	workspace:GetAttributeChangedSignal(attr):Connect(refreshHud)
end
for _, attr in ipairs({ "Money", "InMatch", "VoteAutoSkip", "VoteSkip", "VoteSurrender" }) do
	player:GetAttributeChangedSignal(attr):Connect(refreshHud)
end

-- host-only buttons (start, start match, speed, retry, menu); auto skip, skip and surrender are votes
local function refreshHostButtons()
	local host = isHost()
	retryButton.Text = host and "RETRY" or "WAITING..."
	setButtonColor(retryButton, host and "primary" or "disabled")
	if IS_MATCH_PLACE then
		menuButton.Text = "BACK TO LOBBY" -- anyone can leave once the stage is over
	else
		menuButton.Text = host and "MAIN MENU" or "HOST DECIDES"
	end
	startMatchButton.Text = host and "START MATCH" or "HOST STARTS"
	setButtonColor(startMatchButton, host and "primary" or "disabled")
end
workspace:GetAttributeChangedSignal("HostId"):Connect(function()
	refreshHostButtons()
	refreshHud()
end)
refreshHostButtons()

playButton.MouseButton1Click:Connect(function()
	playMenu.open()
end)
retryButton.MouseButton1Click:Connect(function()
	if isHost() then Remote.Retry:FireServer() end
end)
menuButton.MouseButton1Click:Connect(function()
	if IS_MATCH_PLACE or isHost() then Remote.ReturnToMenu:FireServer() end
end)
-- speed: the host sets it. auto skip: change MY choice (the match goes with the majority)
speedButton.MouseButton1Click:Connect(function()
	if not isHost() then notify(HOST_ONLY) return end
	local speed = workspace:GetAttribute("GameSpeed") or 1
	local options = Config.SpeedOptions
	local idx = table.find(options, speed) or 1
	local nextSpeed = options[idx % #options + 1]
	if not Config.SpeedAllowed(nextSpeed, player) then -- x3 needs the x3 Speed gamepass
		notify(("x%d speed needs the x3 Speed pass (SHOP)"):format(nextSpeed))
		nextSpeed = options[1]
	end
	Remote.SetSpeed:FireServer(nextSpeed)
end)
skipWaveButton.MouseButton1Click:Connect(function()
	Remote.SkipWave:FireServer()
end)
startMatchButton.MouseButton1Click:Connect(function()
	if not isHost() then notify(HOST_ONLY) return end
	Remote.BeginMatch:FireServer()
end)

-- the placement preview follows the mouse (touch: it stays where the player tapped)
-- PLACE is green only when the tapped spot is valid
local function setPlaceReady(ready)
	if placeBar.Ready == ready then return end
	placeBar.Ready = ready
	setButtonColor(placeBar.Place, ready and "confirm" or "disabled")
end
RunService.RenderStepped:Connect(function()
	if not selectedUnit then return end
	local screenPos = UserInputService:GetMouseLocation()
	if touch.active() then
		if not touch.aim then -- hidden until the first tap
			setPlaceReady(false)
			return
		end
		screenPos = touch.aim
	end
	local pos = WorldView.screenToWorld(screenPos)
	local unit = Config.Units[selectedUnit]
	local canPlace = Config.CanPlace(pos, towersFolder, selectedUnit)
	local affordable = (player:GetAttribute("Money") or 0) >= unit.Cost
	WorldView.updateGhost(pos, canPlace and affordable)
	setPlaceReady(canPlace and affordable)
end)

-- ===== Input =====
-- a right-click that did not drag the map cancels placing / closes the refine panel
UserInputService.InputEnded:Connect(function(input)
	if not isPanButton(input.UserInputType) then return end
	local wasDrag = mapDrag and mapDrag.Moved
	mapDrag = nil
	if not wasDrag and input.UserInputType == Enum.UserInputType.MouseButton2 and currentState() == "Playing" then
		selectUnit(nil)
		deselectTower()
	end
end)

-- a click (or a confirmed tap) on the map: place the chosen unit there, or select the unit under it.
-- screenPos is in GetMouseLocation() space (it includes the top bar inset)
local function clickMap(screenPos)
	local pos = WorldView.screenToWorld(screenPos)
	if selectedUnit then
		if placing then return end
		placing = true
		local ok, success, reason = pcall(function()
			return Remote.PlaceTower:InvokeServer(selectedUid, pos)
		end)
		placing = false
		if ok and success then
			selectUnit(nil)
		elseif ok then
			notify(reason or "Cannot place here")
		end
	else
		local model = WorldView.getTowerAt(pos)
		if model then selectTower(model) else deselectTower() end
	end
end

-- Touch: a tap (a touch that barely moves, with no second finger) acts on the map; dragging pans
-- (see TouchPan above) and pinching zooms
do
	local TAP_SLOP = 12        -- pixels a finger may move and still count as a tap
	local PINCH_STEP = 1.3     -- how far the fingers must spread (or close) for one zoom step
	local touches = {}         -- [InputObject] = { Start = Vector3, Multi = bool } for fingers on the map
	local pinchBase = 1

	local function tapMap(screenPos)
		if selectedUnit then
			touch.aim = screenPos -- move the preview here; PLACE puts the unit down
			return
		end
		WorldView.revealHealthBar(WorldView.screenToWorld(screenPos))
		clickMap(screenPos)
	end

	placeBar.Place.MouseButton1Click:Connect(function()
		if not touch.aim then
			notify("Tap the map to choose a spot first")
			return
		end
		clickMap(touch.aim)
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.Touch then return end
		local t = { Start = input.Position, Multi = false }
		if next(touches) then
			-- a second finger: this is a pinch or a two-finger drag, not a tap
			t.Multi = true
			for _, other in pairs(touches) do other.Multi = true end
		end
		touches[input] = t
	end)

	UserInputService.InputEnded:Connect(function(input)
		local t = touches[input]
		if not t then return end
		touches[input] = nil
		if t.Multi or currentState() ~= "Playing" or (input.Position - t.Start).Magnitude > TAP_SLOP then return end
		-- InputObject.Position leaves out the top bar; screenToWorld expects it included
		local inset = game:GetService("GuiService"):GetGuiInset()
		tapMap(Vector2.new(input.Position.X, input.Position.Y) + inset)
	end)

	UserInputService.TouchPinch:Connect(function(_, scale, _, state, processed)
		if processed then return end
		if state == Enum.UserInputState.Begin then
			pinchBase = scale
		elseif scale / pinchBase >= PINCH_STEP then
			WorldView.zoom(1)
			pinchBase = scale
		elseif scale / pinchBase <= 1 / PINCH_STEP then
			WorldView.zoom(-1)
			pinchBase = scale
		end
	end)
end

local UNIT_KEYS = {
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three,
	Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six,
}
UserInputService.InputBegan:Connect(function(input, processed)
	if currentState() ~= "Playing" then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if not processed then clickMap(UserInputService:GetMouseLocation()) end
	elseif not processed and input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == Enum.KeyCode.Q then
			selectUnit(nil)
			deselectTower()
		elseif input.KeyCode == Enum.KeyCode.C then
			WorldView.centerView()
		elseif input.KeyCode == Enum.KeyCode.U then
			tryUpgrade()
		else
			-- 1-6 pick the unit in that loadout slot ([number] on the shop card)
			local slot = table.find(UNIT_KEYS, input.KeyCode)
			if slot then selectUnit(slot) end
		end
	end
end)

-- ===== Stage timer (real time, it does not speed up with x2 / x3) =====
local function formatTime(sec)
	sec = math.max(0, math.floor(sec))
	if sec >= 3600 then
		return ("%d:%02d:%02d"):format(math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60)
	end
	return ("%02d:%02d"):format(math.floor(sec / 60), sec % 60)
end

-- The server publishes StageTime (real seconds) + StageSync (server clock) twice a second;
-- between updates we extrapolate in real time.
local function stageSeconds()
	local state = currentState()
	if state == "Menu" then return 0 end
	local t = workspace:GetAttribute("StageTime") or 0
	if state == "Playing" and workspace:GetAttribute("Phase") == "Match" then
		local sync = workspace:GetAttribute("StageSync") or workspace:GetServerTimeNow()
		t += math.max(0, workspace:GetServerTimeNow() - sync)
	end
	return t
end

task.spawn(function()
	while true do
		timeLabel.Text = "TIME " .. formatTime(stageSeconds())
		task.wait(0.1)
	end
end)

refreshState()
-- fully loaded: no "didn't finish loading" message
waitingFor = nil
if startupGui then startupGui:Destroy() end
