-- PixelArt: all the sprites in the game. One "art pixel" = 1 unit; the screen scales it with a UIScale.
-- A sprite is either
--   * a character grid drawn with plain colored Frames (defs below, no uploads needed), or
--   * an uploaded image, for units that set Config.Units[name].Image (see Config) - this wins
--     over the grid, so a unit can switch to its image as soon as the asset id is filled in.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local PixelArt = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- Creates one solid colored rectangle (in art pixels)
function PixelArt.rect(parent, x, y, w, h, color, transparency)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.Parent = parent
	return f
end
local rect = PixelArt.rect
local WHITE_PX = Color3.new(1, 1, 1)

-- Turns a character grid into a Frame made of as few rectangles as possible
local function buildGrid(rows, palette, flip)
	local h = #rows
	local w = #rows[1]
	local grid = {}
	for y = 1, h do
		grid[y] = {}
		for x = 1, w do
			local sx = flip and (w - x + 1) or x
			local ch = rows[y]:sub(sx, sx)
			grid[y][x] = (ch ~= "." and palette[ch]) and ch or false
		end
	end

	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromOffset(w, h)

	local used = {}
	for y = 1, h do used[y] = {} end
	for y = 1, h do
		for x = 1, w do
			local ch = grid[y][x]
			if ch and not used[y][x] then
				local x2 = x
				while x2 + 1 <= w and grid[y][x2 + 1] == ch and not used[y][x2 + 1] do
					x2 += 1
				end
				local y2 = y
				local grow = true
				while grow and y2 + 1 <= h do
					for xx = x, x2 do
						if grid[y2 + 1][xx] ~= ch or used[y2 + 1][xx] then
							grow = false
							break
						end
					end
					if grow then y2 += 1 end
				end
				for yy = y, y2 do
					for xx = x, x2 do
						used[yy][xx] = true
					end
				end
				rect(root, x - 1, y - 1, x2 - x + 1, y2 - y + 1, palette[ch])
			end
		end
	end
	return root
end

-- ===================== SPRITE DEFINITIONS =====================
local defs = {}

-- Herobrine: blocky figure with glowing white eyes (14 x 18)
defs.Herobrine = {
	rows = {
		"...kkkkkkkk...",
		"..kyyyyyyyyk..",
		"..kyyyyyyyyk..",
		"..kyssssssyk..",
		"..kssssssssk..",
		"..kswwsswwsk..",
		"..ksssSSsssk..",
		"..kssyyyyssk..",
		"...kkkkkkkk...",
		".kcccccccccck.",
		".kssccccccssk.",
		".kssccccccssk.",
		".kssccccccssk.",
		".kkkCCCCCCkkk.",
		"...knnnnnnk...",
		"...knnnnnnk...",
		"...knnkknnk...",
		"...kggkkggk...",
	},
	palette = {
		k = rgb(24, 18, 26), y = rgb(58, 36, 26), s = rgb(156, 108, 78), S = rgb(122, 82, 58),
		w = rgb(255, 255, 255), c = rgb(38, 176, 170), C = rgb(24, 120, 120), n = rgb(62, 52, 168),
		g = rgb(90, 90, 98),
	},
}

-- Placeholder units (#65): the Herobrine block figure in other colours, until they get their own
-- drawing. hair, skin, shirt, shirtShade, pants, eyes
local function blockFigure(hair, skin, shirt, shirtShade, pants, eyes)
	return {
		rows = defs.Herobrine.rows,
		palette = {
			k = rgb(24, 18, 26), y = hair, s = skin, S = skin:Lerp(Color3.new(0, 0, 0), 0.22),
			w = eyes, c = shirt, C = shirtShade, n = pants, g = rgb(60, 56, 64),
		},
	}
end
defs.Slinger = blockFigure(rgb(196, 150, 70), rgb(222, 176, 136), rgb(126, 166, 78), rgb(88, 124, 56), rgb(120, 88, 58), rgb(40, 34, 50))
defs.Skyhunter = blockFigure(rgb(236, 240, 250), rgb(214, 170, 132), rgb(90, 170, 236), rgb(56, 120, 190), rgb(48, 60, 96), rgb(30, 60, 110))
defs.Longshot = blockFigure(rgb(60, 30, 40), rgb(200, 150, 120), rgb(200, 56, 84), rgb(140, 34, 58), rgb(40, 36, 48), rgb(255, 230, 120))
defs.EclipseKnight = blockFigure(rgb(26, 22, 40), rgb(170, 150, 190), rgb(96, 60, 170), rgb(60, 36, 116), rgb(30, 26, 48), rgb(255, 196, 40))

-- Voidseer: spiky white hair, black blindfold, dark high-collar coat, one hand raised (16 x 22)
defs.Voidseer = {
	rows = {
		"....k.kk.kk.k...",
		"...khkhhkhhkhk..",
		"..khhhhhhhhhhhk.",
		".khhhhhhhhhhhhhk",
		".khhHhhhhhhHhhhk",
		".khHhhhHhhhhhHhk",
		"..kHHhHHhhHHhHk.",
		".k.kbbbbbbbbbk..",
		"kskkbebbbbbebk..",
		"kskksssssssssk..",
		"kSkkSsssssssSk..",
		"kcckkccccccckk..",
		"kcckcpccccpccck.",
		".kkccccpcccccck.",
		"..kcpccccccpcSk.",
		"..kccccpcccccck.",
		"..kkCCCCCCCCCkk.",
		"...knnnnpnnnnk..",
		"...knnnk.knnnk..",
		"...knpnk.knpnk..",
		"...kgggk.kgggk..",
		"..kggggk.kggggk.",
	},
	palette = {
		k = rgb(20, 16, 28), h = rgb(246, 244, 252), H = rgb(196, 190, 222),
		b = rgb(30, 28, 40), e = rgb(112, 108, 132), s = rgb(246, 206, 170), S = rgb(214, 168, 134),
		c = rgb(40, 38, 58), p = rgb(92, 72, 146), C = rgb(28, 26, 42), n = rgb(34, 32, 48),
		g = rgb(72, 72, 86),
	},
}

-- Zaruto (Epic): spiky blond hair, forehead plate, whisker marks, black-and-orange jacket (16 x 23)
defs.Zaruto = {
	rows = {
		"...k...kk...k...",
		"..kyk.kyyk.kyk..",
		".kyyykyyyykyyyk.",
		".kyyyyyyyyyyyyk.",
		"kyyYyyyyyyyyYyyk",
		"kyybbmmmmmmbbyyk",
		"kyybbmmMMmmbbyyk",
		".kybbbbbbbbbbyk.",
		"..kssssssssssk..",
		"..kseesssseesk..",
		"..kwsssssssswk..",
		"..kSwsssssswSk..",
		"..kkjjjjjjjjkk..",
		"..kjjjjjzjjjjk..",
		"..kjssjjzjssjk..",
		"..kjjjjjzjjjjk..",
		"..kooooozooook..",
		"..kOooooOzooOk..",
		"..kkkkkkkkkkkk..",
		"..kooookkooook..",
		"..kttookkooook..",
		"..kooookkooook..",
		"..kggggkkggggk..",
	},
	palette = { k = rgb(20, 16, 28), y = rgb(250, 218, 70), Y = rgb(222, 170, 40), b = rgb(36, 34, 48), m = rgb(196, 200, 210), M = rgb(110, 114, 130), s = rgb(246, 206, 170), S = rgb(214, 168, 134), e = rgb(50, 90, 210), w = rgb(200, 120, 110), j = rgb(40, 38, 52), z = rgb(150, 150, 162), o = rgb(240, 132, 44), O = rgb(200, 98, 30), t = rgb(236, 236, 240), g = rgb(96, 66, 50) },
}

-- Fluffy (Epic): straw hat with a red band, big grin, red vest, blue shorts, sandals (16 x 22)
defs.Fluffy = {
	rows = {
		"....kkkkkkkk....",
		"...khhhhhhhhk...",
		"...krrrrrrrrk...",
		"..khhhhhhhhhhk..",
		"khhhhhhhhhhhhhhk",
		".kkaaaaaaaaaakk.",
		"..kassssssssak..",
		"..kssdssssdssk..",
		"..kssqwwwwqcsk..",
		"..kssqTTTTqssk..",
		"..ksssqqqqsssk..",
		".ksvvvvssvvvvsk.",
		".ksvvvvyvvvvvsk.",
		".ksvvvvvvvvvvsk.",
		".kssvvvyvvvvssk.",
		"..kvvvvvvvvvvk..",
		"..kbbbbbbbbbbk..",
		"..kbbbbkkbbbbk..",
		"..kwwwwkkwwwwk..",
		"...ksssk.ksssk..",
		"...ksssk.ksssk..",
		"..kgggk..kgggk..",
	},
	palette = { k = rgb(20, 16, 28), h = rgb(240, 196, 70), r = rgb(190, 40, 46), a = rgb(26, 24, 30), s = rgb(246, 206, 170), d = rgb(20, 16, 28), q = rgb(110, 30, 34), w = rgb(255, 255, 255), T = rgb(222, 100, 110), c = rgb(200, 50, 50), v = rgb(186, 40, 46), y = rgb(250, 210, 60), b = rgb(70, 110, 200), g = rgb(110, 72, 50) },
}

-- Ichitoe (Epic): spiky orange hair, black robe with a white sash, huge blade on his back (18 x 21)
defs.Ichitoe = {
	rows = {
		"...k..kk..k.......",
		"..kok.kook.kok....",
		".koookooookoook...",
		".kooooooooooook...",
		"koooOooooooOoook..",
		"kooooooooooooook..",
		".kosssssssssok..kk",
		"..ksdssssdssk..kWk",
		"..ksssssssssk.kWGk",
		"...kssssssskk.kWGk",
		"..kxxxwwwxxxxkkWGk",
		".kxxxxxwxRxxxxkWGk",
		".ksxxxxxRxxxxsxkGk",
		".kkxxxxRxxxxxkkWGk",
		"..kxWWWWWWWxxk.kGk",
		"..kxxxxxxxxxxk..kk",
		"..kxxxxxxxxxxk....",
		"..kxxxxkkxxxxk....",
		"..kxxxxkkxxxxk....",
		"..kxxxk..kxxxk....",
		"..kwggk..kggwk....",
	},
	palette = { k = rgb(20, 16, 28), o = rgb(250, 140, 40), O = rgb(214, 104, 24), s = rgb(246, 206, 170), d = rgb(30, 24, 28), x = rgb(36, 34, 44), w = rgb(240, 240, 244), R = rgb(170, 40, 44), W = rgb(236, 236, 242), G = rgb(150, 152, 164), g = rgb(150, 104, 60) },
}
-- Summon chest, in two pieces so the lid can fly open: lid (20 x 7) above the base (20 x 8)
local CHEST_PALETTE = {
	k = rgb(46, 30, 16), w = rgb(176, 112, 52), W = rgb(140, 86, 38),
	g = rgb(236, 186, 78), G = rgb(196, 146, 52), l = rgb(255, 236, 160),
}
defs.ChestLid = {
	rows = {
		"........kkkk........",
		"........kGGk........",
		".kkkkkkkkkkkkkkkkkk.",
		".kGggggggggggggggGk.",
		".kgwwwwgwwwwgwwwwgk.",
		".kgwwwwgwwwwgwwwwgk.",
		".kkkkkkkkkkkkkkkkkk.",
	},
	palette = CHEST_PALETTE,
}
defs.ChestBase = {
	rows = {
		".kgwwwwgkkkkgwwwwgk.",
		".kgwwwwgkllkgwwwwgk.",
		".kgWwwwgkGGkgwwwWgk.",
		".kgwwwwgkkkkgwwwwgk.",
		".kgwwwwgwwwwgwwwwgk.",
		".kgWwwwgwwwwgwwwWgk.",
		".kGggggggggggggggGk.",
		".kkkkkkkkkkkkkkkkkk.",
	},
	palette = CHEST_PALETTE,
}

-- Colours for every enemy sprite: built from the tier colour (opts.color)
local function enemyPalette(opts)
	local c = opts.color or rgb(70, 190, 70)
	return {
		k = c:Lerp(Color3.new(0, 0, 0), 0.68),
		l = c:Lerp(Color3.new(1, 1, 1), 0.5),
		m = c,
		d = c:Lerp(Color3.new(0, 0, 0), 0.3),
		w = Color3.new(1, 1, 1),
		e = rgb(30, 30, 50),
		a = rgb(118, 124, 140), -- armour (Tank)
		f = rgb(236, 240, 255), -- wings (Flyer)
	}
end

-- Wisp: the enemy. Its color comes from the enemy tier (12 x 12)
defs.Wisp = {
	rows = {
		".....kk.....",
		"....kllk....",
		"....kllk....",
		"...kllmmk...",
		"..kllmmmmk..",
		".klmmmmmmmk.",
		".kmwemmwemk.",
		".kmmmmmmmmk.",
		".kmmmmmmmmk.",
		".kdmmmmmmdk.",
		"..kddddddk..",
		"..kk.kk.kk..",
	},
	palette = function(opts) return enemyPalette(opts) end,
}

-- Enemy types (Config.EnemyTypes): same tier colours as the wisp
-- Runner: small and quick (10 x 9)
defs.Runner = {
	rows = {
		"....kk....",
		"...kllk...",
		"..kllmmk..",
		".klmmmmmk.",
		"kmwemwemmk",
		"kmmmmmmmk.",
		".kdmmmmdk.",
		"..kddddk..",
		"...k.k....",
	},
	palette = function(opts) return enemyPalette(opts) end,
}
-- Tank: big, with grey armour plates (14 x 12)
defs.Tank = {
	rows = {
		"......kk......",
		".....kllk.....",
		"....kllmmk....",
		"..kkllmmmmkk..",
		".kaakmmmmkaak.",
		"kaaamwemwemaak",
		"kaaammmmmmmaak",
		"kaaammmmmmmaak",
		".kaadmmmmmdak.",
		"..kkddddddkk..",
		"..kaak..kaak..",
		"..kkkk..kkkk..",
	},
	palette = function(opts) return enemyPalette(opts) end,
}
-- Flyer: a wisp with wings (12 x 11); drawn floating above its shadow
defs.Flyer = {
	rows = {
		".....kk.....",
		"....kllk....",
		"kk..kllk..kk",
		"kffkllmmkffk",
		"kfffkmmmkffk",
		".kfkmmmmmkfk",
		"..kmwemwemk.",
		"..kmmmmmmmk.",
		"..kdmmmmmdk.",
		"...kddddk...",
		"....kkkk....",
	},
	palette = function(opts) return enemyPalette(opts) end,
}

-- ===== Episode 1 units (#87): 14 x 19, facing right =====
-- Trail Guide (Rare): a ranger with a bow
defs.TrailGuide = {
	rows = {
		"....kkkkkk....",
		"...kHHHHHHk...",
		"..kHHHHHHHHk..",
		"..kHsssssssk..",
		"..ksssEssEsk..",
		"..kssssssssk..",
		"...kssssssk...",
		"....kkkkkk..w.",
		"...kCCCCCCk.lw",
		"..kCCCCCCCCklw",
		"..ksCCCCCCsklw",
		"..ksCCCCCCsklw",
		"..kkCCbbCCkklw",
		"...kPPPPPPk.w.",
		"...kPPkkPPk...",
		"...kPPk.kPPk..",
		"...kPPk.kPPk..",
		"..kFFFk.kFFFk.",
		"..kkkkk.kkkkk.",
	},
	palette = { k = rgb(30, 22, 18), H = rgb(122, 78, 40), s = rgb(226, 182, 140), E = rgb(40, 30, 30), C = rgb(70, 140, 70), b = rgb(120, 80, 40), P = rgb(110, 84, 56), F = rgb(70, 46, 30), w = rgb(150, 100, 50), l = rgb(235, 230, 210) },
}
-- Blast Miner (Rare): a miner with a lit bomb
defs.BlastMiner = {
	rows = {
		"...kkkkkkkk...",
		"..kHHHHHHHyk..",
		"..kHHHHHHHHk..",
		"..kHsssssssk..",
		"..ksssEssEsk..",
		"..kssssssssk..",
		"...kssssssk...",
		"....kkkkkk....",
		"...kCCCCCCk...",
		"..kCCCCCCCCkg.",
		"..ksCCCCCCskoo",
		"..ksCCCCCCskoo",
		"..kkCCbbCCkkkk",
		"...kPPPPPPk...",
		"...kPPkkPPk...",
		"...kPPk.kPPk..",
		"...kPPk.kPPk..",
		"..kFFFk.kFFFk.",
		"..kkkkk.kkkkk.",
	},
	palette = { k = rgb(28, 24, 22), H = rgb(240, 192, 40), y = rgb(255, 250, 200), s = rgb(222, 176, 136), E = rgb(40, 30, 30), C = rgb(62, 92, 160), b = rgb(150, 110, 50), P = rgb(52, 76, 140), F = rgb(80, 56, 36), o = rgb(40, 40, 46), g = rgb(255, 200, 60) },
}
-- Star Caller (Epic): a star wizard with a staff
defs.StarCaller = {
	rows = {
		"....kkHHkk....",
		"...kHHyHHkk...",
		"..kHHHHHHHHk..",
		"..kHsssssssk.y",
		"..ksssEssEskyy",
		"..kssssssssk.w",
		"...kssssssk..w",
		"....kkkkkk...w",
		"...kCCCCCCk..w",
		"..kCCCCCCCCk.w",
		"..ksCCCCCCsk.w",
		"..ksCCCCCCsk.w",
		"..kkCCbbCCkk.w",
		"...kCCCCCCk..w",
		"...kCCCCCCk..w",
		"...kCCCCCCkk.w",
		"...kPPk.kPPk.w",
		"..kFFFk.kFFFkw",
		"..kkkkk.kkkkk.",
	},
	palette = { k = rgb(24, 20, 40), H = rgb(52, 62, 160), y = rgb(255, 226, 90), s = rgb(226, 186, 150), E = rgb(30, 30, 60), C = rgb(120, 70, 190), b = rgb(230, 190, 80), P = rgb(100, 56, 166), F = rgb(60, 40, 90), w = rgb(140, 100, 60) },
}
-- Hive Keeper (Epic): a beekeeper; sends bees (BeeSummon)
defs.HiveKeeper = {
	rows = {
		"....kkkkkk....",
		".kHHHHHHHHHHk.",
		".kvvvvvvvvvvk.",
		"..vHsssssssv..",
		"..ksssEssEsk..",
		"..kssssssssk..",
		"...kssssssk...",
		"....kkkkkk..w.",
		"...kCCCCCCk.yq",
		"..kCCCCCCCCk..",
		"..ksCCCCCCsk..",
		"..ksCCCCCCsk..",
		"..kkCCbbCCkk..",
		"...kPPPPPPk...",
		"...kPPkkPPk...",
		"...kPPk.kPPk..",
		"...kPPk.kPPk..",
		"..kFFFk.kFFFk.",
		"..kkkkk.kkkkk.",
	},
	palette = { k = rgb(40, 34, 24), H = rgb(232, 214, 160), v = rgb(200, 200, 190), s = rgb(220, 176, 136), E = rgb(40, 30, 30), C = rgb(236, 228, 196), b = rgb(200, 160, 60), P = rgb(222, 214, 184), F = rgb(120, 96, 60), y = rgb(250, 200, 40), q = rgb(40, 30, 20), w = rgb(210, 236, 255) },
}
-- Bone Warden (Legendary): a hooded skull with a soul lantern
defs.BoneWarden = {
	rows = {
		"....kkkkkk....",
		"...kHHHHHHk...",
		"..kHHHHHHHHk..",
		"..kHsssssssk..",
		"..ksssEssEsk..",
		"..kssssssssk..",
		"...kssssssk...",
		"....kkkkkk....",
		"...kCCCCCCk...",
		"..kCCCCCCCCkk.",
		"..ksCCCCCCskgg",
		"..ksCCCCCCskgg",
		"..kkCCbbCCkkk.",
		"...kCCCCCCk...",
		"...kCCCCCCk...",
		"...kPPk.kPPk..",
		"...kPPk.kPPk..",
		"..kFFFk.kFFFk.",
		"..kkkkk.kkkkk.",
	},
	palette = { k = rgb(16, 16, 20), H = rgb(56, 56, 66), s = rgb(214, 210, 190), E = rgb(90, 255, 120), C = rgb(36, 34, 44), b = rgb(90, 255, 120), P = rgb(30, 28, 38), F = rgb(24, 22, 30), g = rgb(120, 255, 150) },
}
-- Molten Knight (Mythic, Limited): molten armour and sword
defs.MoltenKnight = {
	rows = {
		"....kkkkkk....",
		"...kHHHHHHk...",
		"..kHHHHHHHHk..",
		"..kssssssssk..",
		"..kEEEEEEEEk..",
		"..kssssssssk..",
		"...kssssssk.x.",
		"....kkkkkk..x.",
		"...kCCCCCCk.x.",
		"..kCCCCCCCCkx.",
		"..ksCCCCCCskx.",
		"..ksCCCCCCshhh",
		"..kkCCbbCCkk..",
		"...kPPPPPPk...",
		"...kPPkkPPk...",
		"...kPPk.kPPk..",
		"...kPPk.kPPk..",
		"..kFFFk.kFFFk.",
		"..kkkkk.kkkkk.",
	},
	palette = { k = rgb(30, 10, 6), H = rgb(70, 40, 34), s = rgb(90, 56, 46), E = rgb(255, 150, 40), C = rgb(196, 70, 30), b = rgb(255, 190, 60), P = rgb(120, 40, 24), F = rgb(60, 24, 16), x = rgb(255, 120, 40), h = rgb(80, 60, 50) },
}
-- a bee sent by the Hive Keeper (8 x 5)
defs.BeeSummon = {
	rows = {
		"..ww....",
		".wWw.kk.",
		"kyKyKyyk",
		"kyKyKyek",
		".kkkkkk.",
	},
	palette = { w = rgb(226, 242, 255), W = rgb(166, 206, 240), k = rgb(34, 26, 20), y = rgb(250, 200, 40), K = rgb(70, 46, 24), e = rgb(40, 20, 60) },
}

-- ===== Episode 1 monsters (#86): their own colours (not the tier's) =====
-- Green Slime (12 x 9); the Red Slime is the same body in red
defs.GreenSlime = {
	rows = {
		"....kkkk....",
		"..kkggggkk..",
		".kggggglllk.",
		"kggggggglggk",
		"kgwkgggwkggk",
		"kggggggggggk",
		"kdgggggggddk",
		".kddddddddk.",
		"..kkkkkkkk..",
	},
	palette = { k = rgb(14, 60, 34), g = rgb(52, 186, 96), l = rgb(150, 236, 170), d = rgb(30, 132, 66), w = rgb(255, 255, 255) },
}
defs.RedSlime = {
	rows = defs.GreenSlime.rows,
	palette = { k = rgb(70, 14, 14), g = rgb(214, 70, 58), l = rgb(255, 170, 150), d = rgb(150, 40, 34), w = rgb(255, 255, 255) },
}
-- Zombie (16 x 18), facing right with its arms held out
defs.Zombie = {
	rows = {
		"...kkkkkkkk.....",
		"..khhhhhhhhk....",
		"..khhhhhhhhk....",
		"..khsssssshk....",
		"..kssssssssk....",
		"..kserssersk....",
		"..ksssSSsssk....",
		"..ksskkkkssk....",
		"...kkkkkkkkkkkk.",
		"..kcccccccsssssk",
		"..kcccCcccsssssk",
		"..kccCccckkkkkk.",
		"..kcccccck......",
		"...knnnnk.......",
		"...knnnnk.......",
		"...knnknk.......",
		"...knk.knk......",
		"...kgk.kgk......",
	},
	palette = {
		k = rgb(22, 20, 26), h = rgb(46, 44, 48), s = rgb(120, 168, 92), S = rgb(88, 128, 66),
		e = rgb(30, 28, 30), r = rgb(230, 40, 40), c = rgb(62, 112, 150), C = rgb(42, 80, 112),
		n = rgb(84, 62, 120), g = rgb(70, 70, 82),
	},
}
-- Flying Eye (16 x 10), looking right, its torn red veins trailing behind
defs.FlyingEye = {
	rows = {
		"......kkkkk.....",
		"....kkwwwwwkk...",
		"r..kwwwwwwwwwk..",
		".rrkwwvwwwiiiik.",
		"rrrkwvwwwwippik.",
		".rrkwwwvwwippik.",
		"r..kwwwwwwwiiik.",
		"...kwwwwwwwwwk..",
		"....kkwwwwwkk...",
		"......kkkkk.....",
	},
	palette = {
		k = rgb(48, 16, 24), w = rgb(242, 236, 236), v = rgb(200, 50, 50), r = rgb(222, 40, 40),
		i = rgb(64, 96, 224), p = rgb(18, 18, 40),
	},
}

-- Crimson World monsters (stages 7-8)
-- Crimson Madness: the zombie's body in crimson, with glowing yellow eyes
defs.CrimsonMadness = {
	rows = defs.Zombie.rows,
	palette = {
		k = rgb(40, 10, 14), h = rgb(96, 22, 32), s = rgb(204, 92, 92), S = rgb(152, 60, 62),
		e = rgb(44, 10, 12), r = rgb(255, 226, 110), c = rgb(122, 70, 50), C = rgb(90, 50, 36),
		n = rgb(72, 40, 40), g = rgb(52, 40, 40),
	},
}
-- Crimson Mummy (12 x 16): wrapped in red bandages
defs.CrimsonMummy = {
	rows = {
		"...kkkkkk...",
		"..kbbBbbbk..",
		"..kBbbbBbk..",
		"..kbkkbkbk..",
		"..kbbbBbbk..",
		"...kbbbbk...",
		".kkbBbbbBkk.",
		"kbbbBbbbBbbk",
		"kbBbbBbbbbbk",
		"kbbBbbbBbbbk",
		".kbbbBbbbk..",
		".kbBbbbBbk..",
		".kbbbkbbbk..",
		".kbBbkbBbk..",
		".kbbbkbbbk..",
		".kkkk.kkkk..",
	},
	palette = { k = rgb(52, 14, 20), b = rgb(204, 74, 84), B = rgb(150, 40, 52) },
}
-- Crimson Slime: the slime's body, dark crimson
defs.CrimsonSlime = {
	rows = defs.GreenSlime.rows,
	palette = { k = rgb(50, 6, 12), g = rgb(170, 30, 44), l = rgb(240, 120, 120), d = rgb(118, 16, 28), w = rgb(255, 230, 200) },
}
-- Crimson Spider (15 x 10), seen from above, head to the right
defs.CrimsonSpider = {
	rows = {
		"...k...k.......",
		"....k...k.kk...",
		".kkkkkk.kkeek..",
		"kbbbbbbkkbbbbk.",
		"kbBbbBbbkbbbbbk",
		"kbbBbbBbkbbbbbk",
		"kbbbbbbkkbbbbk.",
		".kkkkkk.kkkk...",
		"....k...k.k....",
		"...k...k...k...",
	},
	palette = { k = rgb(40, 10, 14), b = rgb(172, 62, 62), B = rgb(232, 142, 130), e = rgb(255, 210, 80) },
}

-- Dungeon Entrance monsters (stages 9-10)
-- Angry Bones (12 x 16): a skeleton reaching forward; Armored Bones is the same body in red armour
defs.AngryBones = {
	rows = {
		"...kkkkk....",
		"..kwwwwwk...",
		"..kwkwwkwk..",
		"..kwwwwwwk..",
		"...kwkwkk...",
		"....kkk.....",
		"..kkwwwkk...",
		".kwkwkwkwwk.",
		".kwkkwkk.wk.",
		"..kwkwkk....",
		"...kwwk.....",
		"..kwkkwk....",
		"..kwk.kwk...",
		"..kwk..kwk..",
		".kwwk..kwwk.",
		".kkkk..kkkk.",
	},
	palette = { k = rgb(30, 28, 24), w = rgb(228, 222, 192) },
}
defs.ArmoredBones = {
	rows = defs.AngryBones.rows,
	palette = { k = rgb(40, 14, 14), w = rgb(178, 54, 50) },
}
-- Dungeon Slime: the slime's body in dungeon blue
defs.DungeonSlime = {
	rows = defs.GreenSlime.rows,
	palette = { k = rgb(26, 20, 70), g = rgb(112, 100, 214), l = rgb(196, 186, 255), d = rgb(74, 62, 168), w = rgb(255, 255, 255) },
}
-- Cursed Skull (10 x 9): a floating skull with green eyes
defs.CursedSkull = {
	rows = {
		"..kkkkkk..",
		".kwwwwwwk.",
		"kwwwwwwwwk",
		"kwkkwwkkwk",
		"kwkgwwkgwk",
		"kwwwkkwwwk",
		".kwwwwwwk.",
		"..kwkwkwk.",
		"..kkkkkkk.",
	},
	palette = { k = rgb(36, 32, 26), w = rgb(212, 202, 162), g = rgb(120, 255, 140) },
}

-- Underworld monsters (stages 11-12)
-- Underworld Guardian, walking (14 x 16): a horned red demon, wings folded
defs.GuardianWalk = {
	rows = {
		"...k......k...",
		"...hk....kh...",
		"....kkkkkk....",
		"...krrrrrrk...",
		"...kryrrryk...",
		"...krrkkrrk...",
		"....krrrrk....",
		".wwkrrrrrrkww.",
		"wwkrrRRrrrrkww",
		".wkrrRRrrrrkw.",
		"..krrrrrrrrk..",
		"...krrkkrrk...",
		"...krk..krk...",
		"...krk..krk...",
		"..kkrk..krkk..",
		"..kkk....kkk..",
	},
	palette = {
		k = rgb(42, 8, 12), h = rgb(232, 222, 200), r = rgb(212, 62, 60), R = rgb(160, 40, 40),
		y = rgb(255, 222, 80), w = rgb(72, 40, 62),
	},
}
-- Underworld Guardian, flying (16 x 11): the same demon with its wings spread
defs.GuardianFly = {
	rows = {
		"ww............ww",
		"wWw...k..k...wWw",
		"wWWw..kkkk..wWWw",
		"wWWWwkrrrrkwWWWw",
		".wWWwkyrrykwWWw.",
		"..wwwkrkkrkwww..",
		"....krrRRrrk....",
		"....krRRRRrk....",
		".....krrrrk.....",
		".....kr..rk.....",
		"......k..k......",
	},
	palette = {
		k = rgb(42, 8, 12), r = rgb(212, 62, 60), R = rgb(160, 40, 40), y = rgb(255, 222, 80),
		w = rgb(72, 40, 62), W = rgb(116, 62, 92),
	},
}
-- Lava Slime: the slime's body, molten orange
defs.LavaSlime = {
	rows = defs.GreenSlime.rows,
	palette = { k = rgb(92, 30, 0), g = rgb(250, 112, 30), l = rgb(255, 214, 92), d = rgb(202, 62, 12), w = rgb(255, 242, 200) },
}
-- Hellbat (12 x 6): a small bat with burning wings
defs.Hellbat = {
	rows = {
		"k....kk....k",
		"ok..kook..ko",
		"ook.kyyk.koo",
		"oook.kk.kooo",
		".ook....koo.",
		"..o......o..",
	},
	palette = { o = rgb(232, 82, 32), k = rgb(62, 10, 10), y = rgb(255, 232, 80) },
}

-- Corruption World monsters (stages 5-6)
-- Dark Mummy (12 x 16): purple bandages, one red eye
defs.DarkMummy = {
	rows = {
		"...kkkkkk...",
		"..kbbBbbbk..",
		"..kBbbbBbk..",
		"..kbrkbbbk..",
		"..kbbbBbbk..",
		"...kbbbbk...",
		".kkbBbbbBkk.",
		"kbbbBbbbBbbk",
		"kbBbbBbbbbbk",
		"kbbBbbbBbbbk",
		".kbbbBbbbk..",
		".kbBbbbBbk..",
		".kbbbkbbbk..",
		".kbBbkbBbk..",
		".kbbbkbbbk..",
		".kkkk.kkkk..",
	},
	palette = { k = rgb(40, 26, 46), b = rgb(156, 126, 166), B = rgb(104, 82, 118), r = rgb(232, 40, 60) },
}
-- Slimer (16 x 9): a flying slime with dark bat wings
defs.Slimer = {
	rows = {
		"......k..k......",
		"ww...kkkkkk...ww",
		"wWw.kbbbbbbk.wWw",
		"wWWkbbllbbbbkWWw",
		".wWkbllbbbbbkWw.",
		"..wkbbbbbbbbkw..",
		"...kdbbbbbbdk...",
		"....kddddddk....",
		".....kkkkkk.....",
	},
	palette = {
		k = rgb(30, 20, 62), b = rgb(102, 92, 204), l = rgb(192, 182, 242), d = rgb(70, 60, 162),
		w = rgb(62, 62, 72), W = rgb(152, 152, 162),
	},
}
-- Shadow Slime: the slime's body in shadowy purple
defs.ShadowSlime = {
	rows = defs.GreenSlime.rows,
	palette = { k = rgb(30, 20, 46), g = rgb(112, 92, 142), l = rgb(192, 172, 212), d = rgb(80, 62, 110), w = rgb(222, 212, 232) },
}

-- Episode 1 bosses (#86), drawn at Config.Bosses[id].Scale
-- King Slime (18 x 15): a big blue slime with a gold crown
defs.KingSlime = {
	rows = {
		"......y.yy.y......",
		"......yyyyyy......",
		"......yyrryy......",
		"......YYYYYY......",
		"....kkkkkkkkkk....",
		"...kbbbbbbblllk...",
		"..kbbbbbbbbbllbk..",
		".kbbbbbbbbbbbbbbk.",
		".kbbwkbbbbbbwkbbk.",
		"kbbbbbbbbbbbbbbbbk",
		"kbbbbbbbbbbbbbbbbk",
		"kdbbbbbbbbbbbbbbdk",
		"kddbbbbbbbbbbbbddk",
		".kddddddddddddddk.",
		"..kkkkkkkkkkkkkk..",
	},
	palette = {
		y = rgb(255, 210, 60), Y = rgb(190, 140, 30), r = rgb(220, 40, 70), k = rgb(18, 42, 96),
		b = rgb(72, 142, 240), l = rgb(176, 214, 255), d = rgb(40, 92, 190), w = rgb(255, 255, 255),
	},
}
-- Bee Queen (18 x 13), facing right: striped body, big wings, a stinger behind
defs.BeeQueen = {
	rows = {
		"......ww..ww......",
		".....wWWw.wWWw....",
		".....wWWWwwWWWw...",
		"......wWWwwWWw....",
		"....kkkkkkkk.kkk..",
		"...kyyKKyyKKkyyyk.",
		"..kyyyKKyyKKkyeyyk",
		".kyyyyKKyyKKkyyyyk",
		"skyyyyKKyyKKkyyyk.",
		".kyyyKKyyKKkkkkk..",
		"..kyyKKyyKKk......",
		"...kkkkkkkk.......",
		".....k..k.........",
	},
	palette = {
		w = rgb(226, 242, 255), W = rgb(166, 206, 240), k = rgb(34, 26, 20), y = rgb(250, 200, 40),
		K = rgb(70, 46, 24), e = rgb(40, 20, 60), s = rgb(210, 210, 214),
	},
}

-- Giant Worm (stage 6): a head (14 x 14) and body pieces (12 x 10) that trail behind it
defs.WormHead = {
	rows = {
		"..h........h..",
		".hh........hh.",
		".hhk.kkkk.khh.",
		"..kppppppppk..",
		".kppkkkkkkppk.",
		".kpkggggggkpk.",
		"kppkgggkggkppk",
		"kppkwwwwwwkppk",
		"kpppkwwwwkpppk",
		"kpppprrrrppppk",
		".kpggppppggpk.",
		".kppppppppppk.",
		"..kPPPPPPPPk..",
		"...kkkkkkkk...",
	},
	palette = {
		h = rgb(196, 164, 104), k = rgb(42, 24, 32), p = rgb(152, 110, 122), P = rgb(112, 78, 90),
		g = rgb(172, 204, 44), w = rgb(236, 236, 230), r = rgb(190, 60, 72),
	},
}
defs.WormBody = {
	rows = {
		"..kkkkkkkk..",
		".kppppppppk.",
		"kpgkppppkgpk",
		"kppppkkppppk",
		"kpppkggkpppk",
		"spppkwwkppps",
		"kppppkkppppk",
		"kpgkppppkgpk",
		".kPPPPPPPPk.",
		"..kkkkkkkk..",
	},
	palette = {
		k = rgb(42, 24, 32), p = rgb(152, 110, 122), P = rgb(112, 78, 90), g = rgb(172, 204, 44),
		w = rgb(236, 236, 230), s = rgb(70, 48, 56),
	},
}
-- The Brain (stage 8, 20 x 16): a floating brain with an eye in a beating heart, tendrils below
defs.TheBrain = {
	rows = {
		"...kkkkk..kkkkk.....",
		"..kbBbbbk.kbbbBbk...",
		".kbbBbbbbkbbbbBbbk..",
		"kbBbbbkrrrrkbbbBbbk.",
		"kbbbbkrrRRrrkbbbbbk.",
		"kbBbkrrwwwwrrkbBbbk.",
		"kbbbkrwwyywwrkbbbbk.",
		"kbBbkrwwykwwrkbBbbk.",
		"kbbbkrrwwwwrrkbbbbk.",
		".kbbbkrrRRrrkbbbbk..",
		"..kbbbkrrrrkbbbbk...",
		"...kkkkkttkkkkk.....",
		"...t..t.tt.t..t.....",
		"..t...t.tt.t...t....",
		".t...t..tt..t...t...",
		"........tt..........",
	},
	palette = {
		k = rgb(62, 20, 30), b = rgb(234, 142, 152), B = rgb(200, 100, 116), r = rgb(190, 40, 52),
		R = rgb(140, 20, 32), w = rgb(242, 232, 222), y = rgb(232, 200, 40), t = rgb(204, 62, 72),
	},
}
-- Guardian Head (stage 10, 14 x 14): a giant floating skull with glowing eyes
defs.GuardianHead = {
	rows = {
		"...kkkkkkkk...",
		"..kwwwwwwwwk..",
		".kwwwwwwwwwwk.",
		"kwwwwwwwwwwwwk",
		"kwwWwwwwwwWwwk",
		"kwkkkwwwwkkkwk",
		"kwkkrkwwkrkkwk",
		"kwkkkwwwwkkkwk",
		"kwwwwwkkwwwwwk",
		".kwwwwkkwwwwk.",
		"..kwkwkwkwkwk.",
		"..kwwwwwwwwwk.",
		"...kwkwkwkwk..",
		"....kkkkkkk...",
	},
	palette = { k = rgb(32, 30, 24), w = rgb(224, 220, 182), W = rgb(180, 176, 140), r = rgb(255, 70, 60) },
}

-- Golem (stage 12, 20 x 17): a stone guardian with glowing eyes, a sun on its chest and big fists
defs.Golem = {
	rows = {
		".......kkkkkk.......",
		"......kbbbbbbk......",
		".....kbBbbbbBbk.....",
		".....kbyybbyybk.....",
		".....kbbbBBbbbk.....",
		".....kbkkkkkkbk.....",
		"......kbbbbbbk......",
		"..kkkkkbbbbbbkkkkk..",
		".kbbbkbbbyybbbkbbbk.",
		"kbbBbkbbyyyybbkbBbbk",
		"kbbbbkbbbyybbbkbbbbk",
		"kBbbBkbbbbbbbbkBbbBk",
		".kkkkkbbbbbbbbkkkkk.",
		"......kbbkkbbk......",
		".....kbbbk.kbbbk....",
		".....kbbbk..kbbbk...",
		"....kkkkkk..kkkkkk..",
	},
	palette = { k = rgb(52, 24, 10), b = rgb(188, 100, 42), B = rgb(140, 66, 24), y = rgb(255, 204, 64) },
}

-- Little gold arrow shown above the selected unit (7 x 4)
defs.Arrow = {
	rows = {
		"ggggggg",
		".ggggg.",
		"..ggg..",
		"...g...",
	},
	palette = { g = rgb(255, 214, 84) },
}

local templates = {}
local PLACEHOLDER_W, PLACEHOLDER_H = 14, 18

-- The unit's uploaded image settings, or nil when it should use its character grid
local function imageDef(name)
	local unit = Config.Units[name] or Config.Sprites[name] -- Sprites: summons and other non-unit images
	local image = unit and unit.Image
	if type(image) == "table" and type(image.Id) == "string" and image.Id ~= "" then
		return image
	end
	return nil
end

-- An ImageLabel showing one frame of an uploaded sprite (sheet). Pixelated, so it stays crisp when zoomed.
local function buildImage(image, opts)
	local frames = image.Frames or {}
	local cell = frames[opts.frame or "Idle"] or frames.Idle or { 0, 0 }
	local fw, fh = image.FrameSize[1], image.FrameSize[2]
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Image = image.Id
	label.ResampleMode = Enum.ResamplerMode.Pixelated
	label.ScaleType = Enum.ScaleType.Stretch
	label.Size = UDim2.fromOffset(image.Size[1], image.Size[2])
	if opts.flip then
		-- a negative rect width mirrors the image: start at the frame's right edge
		label.ImageRectOffset = Vector2.new((cell[1] + 1) * fw, cell[2] * fh)
		label.ImageRectSize = Vector2.new(-fw, fh)
	else
		label.ImageRectOffset = Vector2.new(cell[1] * fw, cell[2] * fh)
		label.ImageRectSize = Vector2.new(fw, fh)
	end
	return label
end

-- Grey "?" box for a unit that has neither an image nor a character grid yet
local function buildPlaceholder()
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromOffset(PLACEHOLDER_W, PLACEHOLDER_H)
	rect(root, 0, 0, PLACEHOLDER_W, PLACEHOLDER_H, rgb(20, 16, 28))
	rect(root, 1, 1, PLACEHOLDER_W - 2, PLACEHOLDER_H - 2, rgb(120, 124, 140))
	rect(root, 5, 4, 4, 1, WHITE_PX)
	rect(root, 8, 5, 1, 3, WHITE_PX)
	rect(root, 6, 8, 2, 1, WHITE_PX)
	rect(root, 6, 9, 1, 2, WHITE_PX)
	rect(root, 6, 12, 1, 1, WHITE_PX)
	return root
end

-- Returns a fresh copy of a sprite.
-- opts: flip (mirror left-right), tier + color (Wisp), frame ("Idle" / "Attack"... for image sprite sheets),
--       silhouette (a Color3: the whole sprite in that one colour; used for player-colour outlines)
function PixelArt.sprite(name, opts)
	opts = opts or {}
	local image = imageDef(name)
	local def = defs[name]
	local key = table.concat({
		name, tostring(opts.tier or 0), opts.flip and "f" or "n",
		image and ("img:" .. image.Id .. ":" .. tostring(opts.frame or "Idle")) or "grid",
		opts.silhouette and opts.silhouette:ToHex() or "",
	}, "|")
	local tpl = templates[key]
	if not tpl then
		if image then
			tpl = buildImage(image, opts)
			if opts.silhouette then tpl.ImageColor3 = opts.silhouette end -- images can only be tinted
		elseif def then
			local palette = type(def.palette) == "function" and def.palette(opts) or def.palette
			if opts.silhouette then
				local color = opts.silhouette
				palette = setmetatable({}, { __index = function() return color end })
			end
			tpl = buildGrid(def.rows, palette, opts.flip)
		else
			warn("PixelArt: no image or character grid for " .. tostring(name) .. ", showing a placeholder")
			tpl = buildPlaceholder()
		end
		templates[key] = tpl
	end
	local copy = tpl:Clone()
	copy.Name = name
	return copy
end

-- A 1-art-pixel outline around a sprite, in `color`: four silhouettes shifted up / down / left / right.
-- Returns a Frame of (w + 2) x (h + 2) to place at (-1, -1) behind the sprite.
function PixelArt.outline(name, color, flip)
	local w, h = PixelArt.size(name)
	local root = Instance.new("Frame")
	root.Name = "Outline"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromOffset(w + 2, h + 2)
	root.Position = UDim2.fromOffset(-1, -1)
	for _, offset in ipairs({ { 0, 1 }, { 2, 1 }, { 1, 0 }, { 1, 2 } }) do
		local copy = PixelArt.sprite(name, { flip = flip, silhouette = color })
		copy.Position = UDim2.fromOffset(offset[1], offset[2])
		copy.Parent = root
	end
	return root
end

-- Width and height of a sprite in art pixels
function PixelArt.size(name)
	local image = imageDef(name)
	if image then return image.Size[1], image.Size[2] end
	local def = defs[name]
	if def then return #def.rows[1], #def.rows end
	return PLACEHOLDER_W, PLACEHOLDER_H
end

-- A pine tree (14 x 24). tone = optional { mid, light, dark, trunk } colors
function PixelArt.pine(tone)
	tone = tone or {}
	local mid = tone.mid or rgb(40, 102, 62)
	local light = tone.light or rgb(62, 134, 82)
	local dark = tone.dark or rgb(26, 76, 48)
	local trunk = tone.trunk or rgb(92, 62, 40)

	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromOffset(14, 24)

	rect(root, 5, 20, 4, 4, trunk)
	local tiers = {
		{ top = 0, rows = 3, w0 = 2, w1 = 8 },
		{ top = 5, rows = 4, w0 = 4, w1 = 12 },
		{ top = 12, rows = 4, w0 = 6, w1 = 14 },
	}
	for _, t in ipairs(tiers) do
		for r = 0, t.rows - 1 do
			local w = t.w0 + (t.w1 - t.w0) * r / (t.rows - 1)
			w = math.floor(w / 2 + 0.5) * 2
			local x = (14 - w) / 2
			local y = t.top + r * 2
			rect(root, x, y, w, 2, mid)
			if w >= 4 then
				rect(root, x, y, 2, 2, light)
				rect(root, x + w - 2, y, 2, 2, dark)
			end
		end
	end
	return root
end

return PixelArt
