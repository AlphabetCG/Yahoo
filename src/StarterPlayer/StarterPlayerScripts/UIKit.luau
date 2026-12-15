-- UIKit: the shared pixel UI components (#72). Every look comes from UITheme.
--   make, tween, fmt, label, pixelPanel, pixelButton, setButtonColor, scaledRoot, screenFit (moved out of ClientMain)
--   header, tabs, toggle, statBar, slot, currencyBar, bubble, loadingBar, iconButton, setIcon (new)
-- A button takes a role ("primary", "confirm", "nav", "special", "danger", "disabled", "neutral") instead of
-- colours; the old (base, edge, textColor) arguments still work so screens can move over one at a time.
-- Decorations (outline, shine, bottom edge) sit in a Folder, so UIListLayouts and :GetChildren() loops
-- that look for GuiObjects don't see them.

local TweenService = game:GetService("TweenService")

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local MenuKit = require(script.Parent:WaitForChild("MenuKit"))

local C, S, T = UITheme.colors, UITheme.size, UITheme.text
local FONT = UITheme.Font

local UIKit = {}
UIKit.theme = UITheme
UIKit.colors = C

local function make(className, props, parent)
	local inst = Instance.new(className)
	for k, v in pairs(props) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end
UIKit.make = make

local function tween(obj, seconds, props)
	TweenService:Create(obj, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end
UIKit.tween = tween

function UIKit.fmt(n)
	local s = tostring(math.floor(n))
	local k
	repeat
		s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until k == 0
	return s
end

local function deco(parent)
	return make("Folder", { Name = "Deco" }, parent)
end

-- Text shrinks to fit its box but never grows past TextSize. Setting TextSize later still works.
local function fitText(obj)
	obj.TextScaled = true
	local constraint = make("UITextSizeConstraint", { MaxTextSize = math.min(obj.TextSize, 100), MinTextSize = T.MIN }, obj)
	obj:GetPropertyChangedSignal("TextSize"):Connect(function()
		constraint.MaxTextSize = math.min(obj.TextSize, 100)
	end)
end
UIKit.fitText = fitText

local function hasArea(size)
	return size and (size.X.Scale > 0 or size.X.Offset > 0) and (size.Y.Scale > 0 or size.Y.Offset > 0)
end

-- A text label: Arcade font, white, dark outline. It shrinks to fit its box unless the caller sets
-- TextScaled, AutomaticSize or Fit = false.
function UIKit.label(parent, props)
	local fit = props.Fit ~= false
	props.Fit = nil
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or C.WHITE
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0
	props.TextStrokeColor3 = props.TextStrokeColor3 or C.PANEL_EDGE
	fit = fit and props.TextScaled == nil and (props.AutomaticSize == nil or props.AutomaticSize == Enum.AutomaticSize.None) and hasArea(props.Size)
	local l = make("TextLabel", props, parent)
	if fit then fitText(l) end
	return l
end

-- A black outline `t` thick just outside `f`, with stepped pixel corners.
local function steppedOutline(f, t, color)
	local folder = deco(f)
	local z = f.ZIndex
	local function bar(pos, size)
		make("Frame", { Position = pos, Size = size, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z }, folder)
	end
	-- the four sides leave the outer corners open (one step)...
	bar(UDim2.fromOffset(0, -t), UDim2.new(1, 0, 0, t))
	bar(UDim2.new(0, 0, 1, 0), UDim2.new(1, 0, 0, t))
	bar(UDim2.fromOffset(-t, 0), UDim2.new(0, t, 1, 0))
	bar(UDim2.new(1, 0, 0, 0), UDim2.new(0, t, 1, 0))
	-- ...and a square in each inner corner makes the second step
	local h = math.max(1, math.floor(t / 2))
	bar(UDim2.fromOffset(0, 0), UDim2.fromOffset(h, h))
	bar(UDim2.new(1, -h, 0, 0), UDim2.fromOffset(h, h))
	bar(UDim2.new(0, 0, 1, -h), UDim2.fromOffset(h, h))
	bar(UDim2.new(1, -h, 1, -h), UDim2.fromOffset(h, h))
	return folder
end
UIKit.steppedOutline = steppedOutline

-- Panel (board B): navy fill, thick black outline with stepped corners, a thin light line inside.
function UIKit.pixelPanel(parent, props)
	props.BackgroundColor3 = props.BackgroundColor3 or C.PANEL
	props.BorderSizePixel = 0
	local f = make("Frame", props, parent)
	local folder = steppedOutline(f, S.PANEL_OUTLINE, C.PANEL_EDGE)
	local inset = S.PANEL_OUTLINE
	local inner = make("Frame", {
		Position = UDim2.fromOffset(inset, inset),
		Size = UDim2.new(1, -inset * 2, 1, -inset * 2),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = f.ZIndex,
	}, folder)
	make("UIStroke", { Color = C.BORDER, Thickness = S.PANEL_INNER, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inner)
	return f
end

-- ===== buttons =====
-- Flat face, light top edge, thick darker bottom edge; it moves down while pressed.
local buttons = setmetatable({}, { __mode = "k" }) -- button -> { Base, Shine, Shade, Stroke }

local function styleOf(base, edge, textColor)
	if type(base) == "string" then
		return UITheme.roles[base] or UITheme.roles.neutral
	end
	return {
		Base = base or C.BTN,
		Edge = edge or C.PANEL_EDGE,
		Text = textColor or C.GOLD,
		Stroke = true,
	}
end

local function paint(b, pressed)
	local state = buttons[b]
	local base = state.Base
	state.Shine.BackgroundColor3 = pressed and base:Lerp(C.BLACK, 0.2) or base:Lerp(C.WHITE, 0.35)
	state.Shade.BackgroundColor3 = base:Lerp(state.Edge, 0.55)
	state.Shade.Size = UDim2.new(1, 0, 0, pressed and (S.BUTTON_EDGE - S.BUTTON_PRESS) or S.BUTTON_EDGE)
	state.Shade.Position = UDim2.new(0, 0, 1, pressed and -(S.BUTTON_EDGE - S.BUTTON_PRESS) or -S.BUTTON_EDGE)
end

-- Recolour a button: a role name (also sets the outline and text colour) or a Color3 (the face only).
function UIKit.setButtonColor(b, color)
	local state = buttons[b]
	if not state then
		-- not a pixelButton: just recolour it
		tween(b, 0.12, { BackgroundColor3 = type(color) == "string" and styleOf(color).Base or color })
		return
	end
	if type(color) == "string" then
		local style = styleOf(color)
		state.Base, state.Edge = style.Base, style.Edge
		state.Stroke.Color = style.Edge
		b.TextColor3 = style.Text
		b.TextStrokeColor3 = style.Edge
		b.TextStrokeTransparency = style.Stroke and 0 or 1
	else
		state.Base = color
	end
	tween(b, 0.12, { BackgroundColor3 = state.Base })
	paint(b, false)
end

-- pixelButton(parent, text, size, position, textSize, role)
-- pixelButton(parent, text, size, position, textSize, base, edge, textColor) (old form)
function UIKit.pixelButton(parent, text, size, position, textSize, base, edge, textColor)
	local style = styleOf(base, edge, textColor)
	local b = make("TextButton", {
		Size = size,
		Position = position,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = style.Base,
		BorderSizePixel = 0,
		Text = text,
		Font = FONT,
		TextSize = textSize or T.BUTTON,
		TextColor3 = style.Text,
		TextStrokeTransparency = style.Stroke and 0 or 1,
		TextStrokeColor3 = style.Edge,
		AutoButtonColor = false,
	}, parent)
	fitText(b)
	local stroke = make("UIStroke", { Color = style.Edge, Thickness = S.BUTTON_OUTLINE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	local folder = deco(b)
	local shine = make("Frame", { Size = UDim2.new(1, 0, 0, S.BUTTON_SHINE), BorderSizePixel = 0, ZIndex = b.ZIndex }, folder)
	local shade = make("Frame", { BorderSizePixel = 0, ZIndex = b.ZIndex }, folder)
	buttons[b] = { Base = style.Base, Edge = style.Edge, Shine = shine, Shade = shade, Stroke = stroke }
	paint(b, false)

	-- pressed: the button moves down and its bottom edge gets thinner, so it looks pushed in
	local restPosition = nil
	local function release()
		if restPosition then
			b.Position = restPosition
			restPosition = nil
		end
		paint(b, false)
	end
	b.MouseEnter:Connect(function()
		tween(b, 0.1, { BackgroundColor3 = buttons[b].Base:Lerp(C.WHITE, 0.18) })
	end)
	b.MouseLeave:Connect(function()
		release()
		tween(b, 0.1, { BackgroundColor3 = buttons[b].Base })
	end)
	b.MouseButton1Down:Connect(function()
		if not restPosition then
			restPosition = b.Position
			b.Position = restPosition + UDim2.fromOffset(0, S.BUTTON_PRESS)
		end
		paint(b, true)
		tween(b, 0.04, { BackgroundColor3 = buttons[b].Base:Lerp(C.BLACK, 0.2) })
	end)
	b.MouseButton1Up:Connect(function()
		release()
		tween(b, 0.1, { BackgroundColor3 = buttons[b].Base })
	end)
	b:GetPropertyChangedSignal("Visible"):Connect(release)
	return b
end

-- A pixel icon in the middle of a button, or at its left end when `left` is true (next to its text).
-- Replaces any icon it had. tint colours the icon's "x" pixels.
function UIKit.setIcon(b, iconName, px, tint, left)
	local old = b:FindFirstChild("ButtonIcon")
	if old then old:Destroy() end
	local icon = MenuKit.icon(iconName, px or 3, tint)
	icon.Name = "ButtonIcon"
	local y = -math.floor(S.BUTTON_PRESS / 2)
	icon.AnchorPoint = left and Vector2.new(0, 0.5) or Vector2.new(0.5, 0.5)
	icon.Position = left and UDim2.new(0, 14, 0.5, y) or UDim2.new(0.5, 0, 0.5, y)
	icon.Parent = b
	return icon
end

-- A button that shows a pixel icon instead of text.
function UIKit.iconButton(parent, iconName, size, position, role, px, tint)
	local b = UIKit.pixelButton(parent, "", size, position, nil, role or "neutral")
	UIKit.setIcon(b, iconName, px, tint)
	return b
end

-- ===== small screens =====
-- The HUD and the main menu buttons are laid out for a 1280 x 720 screen. scaledRoot puts a frame
-- with a UIScale in `parent` that shrinks everything inside it on smaller screens; the frame is
-- sized 1 / scale, so it still covers the whole parent. onScale(scale) runs whenever it changes.
function UIKit.scaledRoot(parent, onScale)
	local root = make("Frame", { Name = "Scaled", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, parent)
	local uiScale = make("UIScale", {}, root)
	local function fit()
		local view = workspace.CurrentCamera.ViewportSize
		local s = math.clamp(math.min(view.X / 1280, view.Y / 720), 0.5, 1)
		uiScale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
		if onScale then onScale(s) end
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
	return root
end

-- how much a w x h popup must shrink to fit on the screen (1 = it fits as it is)
function UIKit.screenFit(w, h)
	local view = workspace.CurrentCamera.ViewportSize
	return math.min(1, (view.X - 24) / w, (view.Y - 24) / h)
end

-- ===== components =====

-- Header bar (board B): navy-to-blue gradient, white top edge, a little wider than its panel, white title.
-- opts: y (offset from the panel's top), height, icon (a MenuKit icon name), textSize.
-- Returns the bar, its title label and the row that holds the icon + title.
function UIKit.header(parent, title, opts)
	opts = opts or {}
	local o = S.HEADER_OVERHANG
	local h = opts.height or S.HEADER_HEIGHT
	local bar = make("Frame", {
		Name = "Header",
		Position = UDim2.new(0, -o, 0, opts.y or 0),
		Size = UDim2.new(1, o * 2, 0, h),
		BackgroundColor3 = C.WHITE,
		BorderSizePixel = 0,
		ZIndex = parent.ZIndex,
	}, parent)
	make("UIGradient", { Color = ColorSequence.new(C.HEADER_TOP, C.HEADER_BOTTOM), Rotation = 90 }, bar)
	steppedOutline(bar, S.PANEL_OUTLINE, C.PANEL_EDGE)
	make("Frame", { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.HEADER_EDGE, BorderSizePixel = 0, ZIndex = bar.ZIndex }, deco(bar))

	local row = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, bar)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	if opts.icon then
		local icon = MenuKit.icon(opts.icon, 4)
		icon.LayoutOrder = 1
		icon.Parent = row
	end
	local titleLabel = UIKit.label(row, {
		LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, h - 8),
		Text = title, TextSize = opts.textSize or T.TITLE, TextColor3 = C.WHITE,
	})
	return bar, titleLabel, row
end

-- A row of tabs (blue = the selected one). onSelect(index, name) runs when a tab is clicked.
-- Returns { Frame, Buttons, select(index), selected() }.
function UIKit.tabs(parent, names, position, size, onSelect, textSize)
	local tabs = { Buttons = {} }
	local current = nil
	tabs.Frame = make("Frame", { Position = position, Size = size, BackgroundTransparency = 1 }, parent)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, S.GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabs.Frame)
	local n = #names
	function tabs.select(index)
		current = index
		for i, b in ipairs(tabs.Buttons) do
			UIKit.setButtonColor(b, i == index and "nav" or "neutral")
		end
	end
	function tabs.selected() return current end
	for i, name in ipairs(names) do
		local b = UIKit.pixelButton(tabs.Frame, name, UDim2.new(1 / n, -S.GAP * (n - 1) / n, 1, 0), UDim2.new(), textSize or T.BUTTON, "neutral")
		b.AnchorPoint = Vector2.zero
		b.LayoutOrder = i
		b.MouseButton1Click:Connect(function()
			tabs.select(i)
			if onSelect then onSelect(i, name) end
		end)
		tabs.Buttons[i] = b
	end
	return tabs
end

-- Two-part switch: the left half lights green when on, the right half red when off.
-- onChange(value) runs when the player flips it (it can also be set later as toggle.onChange).
-- Returns { Button, set(value), get(), onChange }.
function UIKit.toggle(parent, position, size, value, onChange, labels)
	labels = labels or { "ON", "OFF" }
	local toggle = { onChange = onChange }
	local b = make("TextButton", {
		Position = position, Size = size, BackgroundColor3 = C.BAR_BACK, BorderSizePixel = 0, Text = "", AutoButtonColor = false,
	}, parent)
	make("UIStroke", { Color = C.PANEL_EDGE, Thickness = S.BUTTON_OUTLINE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	local halves = {}
	for i = 1, 2 do
		local half = make("Frame", {
			Position = UDim2.new((i - 1) / 2, i == 2 and 2 or 0, 0, 0), Size = UDim2.new(0.5, -2, 1, 0),
			BorderSizePixel = 0, BackgroundColor3 = C.BAR_BACK,
		}, b)
		local text = UIKit.label(half, { Size = UDim2.fromScale(1, 1), Text = labels[i], TextSize = T.BODY })
		halves[i] = { Frame = half, Text = text }
	end
	toggle.Button = b
	function toggle.get() return value end
	function toggle.set(v)
		value = v and true or false
		local on, off = halves[1], halves[2]
		on.Frame.BackgroundColor3 = value and C.ON or C.BAR_BACK
		off.Frame.BackgroundColor3 = value and C.BAR_BACK or C.OFF
		on.Text.TextTransparency = value and 0 or 0.6
		off.Text.TextTransparency = value and 0.6 or 0
	end
	toggle.set(value)
	b.MouseButton1Click:Connect(function()
		toggle.set(not value)
		if toggle.onChange then toggle.onChange(value) end
	end)
	return toggle
end

-- Stat bar (board A): a round icon at the left end and a coloured fill. Returns { Frame, Fill, Text, set(fraction, text) }.
function UIKit.statBar(parent, iconName, position, size, color)
	local stat = {}
	local frame = make("Frame", { Position = position, Size = size, BackgroundTransparency = 1 }, parent)
	local h = size.Y.Offset > 0 and size.Y.Offset or 24
	local back = make("Frame", {
		Position = UDim2.fromOffset(h / 2, 4), Size = UDim2.new(1, -h / 2, 1, -8), BackgroundColor3 = C.BAR_BACK, BorderSizePixel = 0,
	}, frame)
	make("UIStroke", { Color = C.PANEL_EDGE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, back)
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color or C.GREEN, BorderSizePixel = 0 }, back)
	make("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.WHITE, BackgroundTransparency = 0.6, BorderSizePixel = 0 }, fill)
	local text = UIKit.label(back, { Position = UDim2.fromOffset(h / 2 + 4, 0), Size = UDim2.new(1, -(h / 2 + 8), 1, 0), Text = "", TextSize = T.SMALL })
	local disc = make("Frame", { Size = UDim2.fromOffset(h, h), BackgroundColor3 = C.PANEL_LIGHT, BorderSizePixel = 0 }, frame)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, disc)
	make("UIStroke", { Color = C.PANEL_EDGE, Thickness = 2 }, disc)
	if iconName then
		local icon = MenuKit.icon(iconName, math.max(1, math.floor((h - 6) / 8)))
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Parent = disc
	end
	stat.Frame, stat.Fill, stat.Text = frame, fill, text
	function stat.set(fraction, label)
		fill.Size = UDim2.fromScale(math.clamp(fraction or 0, 0, 1), 1)
		if label then text.Text = label end
	end
	return stat
end

-- Slot (board A): a dark inset square. props are applied to the Frame.
function UIKit.slot(parent, props)
	props.BackgroundColor3 = props.BackgroundColor3 or C.SLOT
	props.BorderSizePixel = 0
	local f = make("Frame", props, parent)
	make("UIStroke", { Color = C.SLOT_EDGE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	-- inset: a dark shadow along the top and left edges
	local folder = deco(f)
	make("Frame", { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.BLACK, BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = f.ZIndex }, folder)
	make("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.BLACK, BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = f.ZIndex }, folder)
	return f
end

-- Currency bar: icon, amount and a green + button on the right (hidden when onPlus is nil).
-- Returns the bar, its amount label and the + button.
function UIKit.currencyBar(parent, iconName, position, size, color, onPlus)
	local bar = make("Frame", { Position = position, Size = size, BackgroundColor3 = C.PANEL_EDGE, BackgroundTransparency = 0.2, BorderSizePixel = 0 }, parent)
	make("UIStroke", { Color = C.PANEL_EDGE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bar)
	local h = size.Y.Offset
	local px = math.max(2, math.floor((h - 8) / 8))
	local icon = MenuKit.icon(iconName, px)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 4, 0.5, 0)
	icon.Parent = bar
	local plusW = onPlus and h or 0
	local left = icon.Size.X.Offset + 8
	local text = UIKit.label(bar, {
		Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -(left + plusW + 6), 1, 0),
		Text = "0", TextSize = math.max(T.SMALL, h - 12), TextColor3 = color or C.WHITE, TextXAlignment = Enum.TextXAlignment.Right,
	})
	local plus = nil
	if onPlus then
		plus = UIKit.iconButton(bar, "Plus", UDim2.fromOffset(h - 4, h - 4), UDim2.new(1, -h / 2, 0.5, 0), "confirm", math.max(1, math.floor((h - 12) / 8)))
		plus.MouseButton1Click:Connect(onPlus)
	end
	return bar, text, plus
end

-- Speech bubble (board A): white box, dark text, a stepped tail. tail = "bottom" (default), "left" or "none".
-- Returns the bubble and its label.
function UIKit.bubble(parent, text, props, tail)
	props.BackgroundColor3 = C.BUBBLE
	props.BorderSizePixel = 0
	local f = make("Frame", props, parent)
	steppedOutline(f, 3, C.PANEL_EDGE)
	local l = UIKit.label(f, {
		Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 1, -8), Text = text, TextSize = T.BODY,
		TextColor3 = C.BUBBLE_TEXT, TextStrokeTransparency = 1, TextWrapped = true,
	})
	tail = tail or "bottom"
	if tail ~= "none" then
		local folder = deco(f)
		for i = 0, 2 do
			local w = 12 - i * 4
			if tail == "bottom" then
				make("Frame", { Position = UDim2.new(0, 18 + i * 2, 1, i * 4), Size = UDim2.fromOffset(w, 4), BackgroundColor3 = C.BUBBLE, BorderSizePixel = 0 }, folder)
			else
				make("Frame", { Position = UDim2.new(0, -4 - i * 4, 0, 12 + i * 2), Size = UDim2.fromOffset(4, w), BackgroundColor3 = C.BUBBLE, BorderSizePixel = 0 }, folder)
			end
		end
	end
	return f, l
end

-- Segmented loading bar: `segments` blocks that light up from the left. Returns { Frame, set(fraction) }.
function UIKit.loadingBar(parent, position, size, segments, color)
	local bar = {}
	segments = segments or 12
	local frame = make("Frame", { Position = position, Size = size, BackgroundColor3 = C.BAR_BACK, BorderSizePixel = 0 }, parent)
	steppedOutline(frame, 3, C.PANEL_EDGE)
	local blocks = {}
	for i = 1, segments do
		blocks[i] = make("Frame", {
			Position = UDim2.new((i - 1) / segments, 3, 0, 3), Size = UDim2.new(1 / segments, -4, 1, -6),
			BackgroundColor3 = color or C.GOLD, BorderSizePixel = 0, BackgroundTransparency = 1,
		}, frame)
	end
	bar.Frame = frame
	function bar.set(fraction)
		local lit = math.floor(math.clamp(fraction or 0, 0, 1) * segments + 0.5)
		for i, block in ipairs(blocks) do
			block.BackgroundTransparency = i <= lit and 0 or 1
		end
	end
	bar.set(0)
	return bar
end

return UIKit
