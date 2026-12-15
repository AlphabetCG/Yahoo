-- UITheme: every colour, outline thickness, spacing and text size the UI uses (#72).
-- Panels and buttons follow template board B (navy panels, coloured buttons); icons and widgets
-- follow board A. Change a value here and every screen built with UIKit follows.
-- Rarity / role / element colours stay in Config: they mean something in the game, not the theme.

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local UITheme = {}
UITheme.rgb = rgb
UITheme.Font = Enum.Font.Arcade

-- ===== colours =====
-- The old ClientMain names (PANEL, GOLD, GREEN_BTN...) are kept so screens can move over one at a time.
local C = {
	-- panels (board B)
	PANEL = rgb(30, 36, 56),
	PANEL_LIGHT = rgb(48, 58, 88),
	PANEL_EDGE = rgb(12, 14, 24),   -- the thick outline round panels and buttons
	BORDER = rgb(104, 120, 168),    -- the thin light line inside a panel
	HEADER_TOP = rgb(44, 58, 122),  -- header gradient: navy...
	HEADER_BOTTOM = rgb(72, 122, 214), -- ...to blue
	HEADER_EDGE = rgb(236, 244, 255), -- the white line along the header's top
	SLOT = rgb(18, 22, 36),         -- inset slot squares (board A)
	SLOT_EDGE = rgb(64, 76, 112),
	BUBBLE = rgb(250, 250, 244),    -- speech bubbles (board A)
	BUBBLE_TEXT = rgb(40, 34, 30),
	BAR_BACK = rgb(14, 16, 26),     -- the empty part of stat and loading bars
	PROGRESS = rgb(80, 140, 220),   -- a stat bar's fill while it is not done yet

	-- lists and cards inside menu screens
	LIST_BACK = rgb(20, 24, 40),    -- behind a scrolling list
	CARD = rgb(48, 58, 88),         -- a card or row
	CARD_SELECTED = rgb(70, 84, 128),
	CARD_DONE = rgb(24, 28, 44),    -- claimed / used up
	CARD_READY = rgb(48, 96, 64),   -- something to claim now
	CARD_FEATURED = rgb(84, 68, 40), -- the big prize, BEST VALUE...

	-- text
	GOLD = rgb(255, 208, 84),
	RED = rgb(255, 104, 104),
	GREEN = rgb(116, 232, 116),
	WHITE = Color3.new(1, 1, 1),
	BLACK = Color3.new(0, 0, 0),
	TEXT_DIM = rgb(190, 200, 224),
	TEXT_DARK = rgb(70, 40, 16),    -- dark brown, on yellow / blue / pink buttons
	GEMS = rgb(120, 220, 255),

	-- legacy button colours (setButtonColor with a Color3 still works)
	BTN = rgb(58, 70, 106),
	GREEN_BTN = rgb(62, 160, 84), GREEN_EDGE = rgb(20, 70, 36),
	RED_BTN = rgb(194, 66, 66), RED_EDGE = rgb(90, 24, 28),
	GREY_BTN = rgb(98, 100, 116),

	-- result lettering (board A): CLEAR / GAME OVER
	CLEAR = rgb(96, 176, 255),
	GAME_OVER = rgb(236, 72, 72),

	-- toggles: on / off
	ON = rgb(72, 184, 92),
	OFF = rgb(214, 70, 70),
}
C.rgb = rgb
UITheme.colors = C

-- ===== button roles =====
-- A colour means the same thing on every screen (see #71). Base = the face, Edge = the outline and
-- the thick bottom edge, Text = the label colour; dark text has no outline (Stroke = false).
UITheme.roles = {
	primary = { Base = rgb(255, 200, 60), Edge = rgb(150, 92, 16), Text = C.TEXT_DARK, Stroke = false }, -- PLAY, START, OPEN SUMMON
	confirm = { Base = rgb(72, 184, 92), Edge = rgb(24, 86, 42), Text = C.WHITE, Stroke = true },         -- CLAIM, BUY, EQUIP, UPGRADE
	nav = { Base = rgb(92, 160, 236), Edge = rgb(30, 70, 140), Text = C.TEXT_DARK, Stroke = false },       -- tabs, INVENTORY, BACK
	special = { Base = rgb(244, 128, 196), Edge = rgb(140, 44, 104), Text = C.TEXT_DARK, Stroke = false },  -- SUMMON, TRAIT ROLL, AUTO ROLL
	danger = { Base = rgb(214, 70, 70), Edge = rgb(96, 24, 28), Text = C.WHITE, Stroke = true },           -- SELL, SCRAP, SURRENDER, X
	disabled = { Base = rgb(120, 124, 140), Edge = rgb(58, 60, 74), Text = C.WHITE, Stroke = true },       -- not available
	neutral = { Base = C.BTN, Edge = C.PANEL_EDGE, Text = C.GOLD, Stroke = true },                        -- the old default button
}

-- ===== sizes (pixels, at 1280 x 720) =====
UITheme.size = {
	PANEL_OUTLINE = 4,  -- thick black line round a panel; its corners are stepped by the same amount
	PANEL_INNER = 2,    -- the thin light line inside it
	BUTTON_OUTLINE = 3,
	BUTTON_SHINE = 3,   -- light top edge
	BUTTON_EDGE = 6,    -- thick darker bottom edge
	BUTTON_PRESS = 3,   -- how far a button moves down while pressed
	HEADER_HEIGHT = 52,
	HEADER_OVERHANG = 8, -- the header is this much wider than its panel on each side
	PAD = 12,           -- space between a panel's edge and its content
	GAP = 8,            -- space between items in a row or column
	TOUCH = 44,         -- smallest size for anything a finger presses
}

UITheme.text = {
	TITLE = 30,
	HEADER = 26,
	BUTTON = 26, -- buttons shrink their text to fit, so this is the largest it gets
	BODY = 18,
	SMALL = 14,
	MIN = 8, -- labels that shrink to fit never go below this
}

return UITheme
