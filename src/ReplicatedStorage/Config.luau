-- Config: all the numbers you may want to tweak live here.
-- Used by both the server (GameServer) and the client (ClientMain).

local Config = {}

-- ===== Game rules =====
Config.StartMoney = 650
Config.StartLives = 100
Config.TotalRounds = 15
Config.RewardPerPop = 2        -- money per whole enemy health point removed
Config.RoundBonus = 160        -- money for reaching round 2 (each following round adds RoundBonusStep more)
Config.RoundBonusStep = 30     -- (solo full clear: about 13,200 money in total = 2.6 maxed Herobrines)
Config.DebugEconomy = false    -- print every player's income by source (start / pops / round bonus / refunds) when a stage ends
Config.PrepTime = 60           -- seconds of preparation before the match starts (players can also press START MATCH)
Config.MaxSpawnTime = 50       -- a wave spawns all of its enemies within this many seconds (x1 speed); big waves spawn faster
Config.EnemiesBase = 5         -- enemies in a wave = EnemiesBase + (round - 1) * EnemiesPerRound
Config.EnemiesPerRound = 3     -- (5 in round 1, 8 in round 2 ... 47 in round 15)
Config.HpPerRound = 0.09       -- enemy health = Tiers[tier].HP * (1 + HpPerRound * (round - 1))
Config.SkipSpawnMin = 0.6       -- AUTO SKIP ON: the next round starts once this share of the wave has appeared
Config.SkipSpawnMax = 0.7       -- (a random value between Min and Max is picked every round)
Config.WaveClearTime = 20       -- AUTO SKIP OFF: after the last enemy of a wave appears, the next round starts
                                -- when this many seconds (game time) have passed or every enemy is gone
Config.AutoSkipDefault = true   -- AUTO SKIP on/off when the game loads (players can toggle it in game)
Config.SpawnInterval = 2.2     -- seconds between enemies (bigger = slower spawning)
Config.EnemySpacing = 6        -- studs between two enemies: they walk the path center in single file,
                               -- a faster one queues behind a slower one, and spawning waits for room
Config.SpawnGrace = 0.1        -- real seconds a new enemy stays untargetable, so clients have drawn it before units shoot it
Config.ShotTravel = 0.12       -- real seconds a shot takes to land; damage is applied when the bolt arrives
Config.SpeedOptions = { 1, 2, 3 } -- game speed choices (x1, x2, x3)
Config.TimeScale = 0.8         -- the whole game runs at this speed (x1 = 80 %): enemies, attacks, spawning, timers in game time
Config.SellRefund = 0.5        -- selling a unit returns this share of everything spent on it
Config.TargetModes = { "First", "Last", "Strongest", "Weakest", "Closest", "None" }

-- ===== Multiplayer (one server = one match) =====
Config.MaxPartySize = 4        -- players who can play a stage together; anyone else in the server spectates
-- Money is shared: every pop and round bonus pays EVERY player in the match this share of the solo amount
-- (index = number of players), so nobody steals kills. 2 players: 2 x 0.65 = 1.3x the solo income in total.
Config.TeamIncome = { 1.0, 0.65, 0.5, 0.42 }
Config.HpPerExtraPlayer = 0.35 -- enemies get +35% health for every player after the first
-- every player gets one of these colours: their units are outlined in it and it shows in the party panel
Config.PlayerColors = {
	Color3.fromRGB(70, 200, 255),  -- cyan
	Color3.fromRGB(255, 90, 200),  -- pink
	Color3.fromRGB(140, 240, 80),  -- lime
	Color3.fromRGB(255, 160, 50),  -- orange
}

-- ===== Places =====
-- The same scripts run in both places of the experience; they check game.PlaceId to know which one this is.
--   Lobby = the start place: menus, inventory, summon, lobby rooms. No map: START always
--           teleports the room to the Match place. (Synced with default.project.json.)
--   Match = the Match place: the map and the stages. (Synced with match.project.json.)
-- Set Match to 0 to keep everything in one place (needs the map in that place: use match.project.json).
Config.Places = {
	Match = 114181242148498,
}

-- "Lobby", "Match", or "Single" (Config.Places.Match = 0: menus and stages in the same place)
function Config.PlaceRole()
	if Config.Places.Match == 0 then return "Single" end
	return game.PlaceId == Config.Places.Match and "Match" or "Lobby"
end

-- ===== Play: modes > maps > stages =====
-- PLAY opens: Select Mode > Select Map > Select Stage > Create Lobby (Public / Friends / Invite) or
-- Matchmaking > Invite players + Start.
Config.ModeOrder = { "Story", "Infinite", "Challenge", "Raid" }
Config.Modes = {
	Story = { Name = "Story", Color = Color3.fromRGB(90, 170, 255), Desc = "Episodes of 12 stages. Clear a stage to unlock the next one; a boss every 2 stages." },
	Infinite = { Name = "Infinite", Color = Color3.fromRGB(170, 100, 255), Desc = "Endless waves that keep getting stronger. A boss every 10 rounds." },
	Challenge = { Name = "Challenge", Color = Color3.fromRGB(255, 150, 50), Desc = "Stages with special rules. Bigger rewards." },
	Raid = { Name = "Raid", Color = Color3.fromRGB(240, 70, 80), Desc = "A boss every round, each one tougher than the last." },
}

-- Map = the path and hills a stage is played on. Each map has its own Path and Hills (set further
-- down, see "Maps: paths and hills"); Ground = the colour of its grass. Config.SetMap(mapId) makes a
-- map the current one (the server does it when a stage starts, clients when workspace.MapId changes).
Config.MapOrder = { "Meadow", "Grove", "Forest", "ForestNight", "Corruption", "Crimson", "Dungeon", "Underworld" }
Config.Maps = {
	Meadow = { Name = "Sunny Meadow", Waypoints = "Waypoints", Color = Color3.fromRGB(110, 190, 80) },
	Grove = { Name = "Twilight Grove", Color = Color3.fromRGB(80, 150, 130), Ground = Color3.fromRGB(70, 140, 104) },
	-- Episode 1 (#82): painted maps (see "Painted maps" further down). Coordinates are in the painting's
	-- pixels (assets/maps/<File>.png); check them in Studio with the /mapdebug chat command.
	Forest = { Name = "Forest", Color = Color3.fromRGB(110, 200, 80), Ground = Color3.fromRGB(46, 132, 50),
		Image = { File = "Forest", Size = { 1856, 1344 }, Tiles = { 2, 2 }, OffsetPx = { 128, 192 }, StudsPerPx = 0.15 },
		PathPx = { { 60, 248 }, { 484, 248 }, { 484, 424 }, { 210, 424 }, { 210, 792 }, { 723, 792 }, { 723, 250 },
			{ 1032, 250 }, { 1032, 640 }, { 1382, 640 }, { 1382, 194 }, { 1445, 194 } },
		PathWidthPx = 28,
		HillsPx = { { 345, 330, 55 }, { 880, 372, 55 }, { 490, 690, 55 }, { 1253, 525, 58 } },
		BlockedPx = {
			-- the river (the bridge is part of the path, so it is covered by the path rule)
			{ Line = { { 1163, 0 }, { 1184, 64 }, { 1180, 128 }, { 1174, 192 }, { 1178, 256 }, { 1165, 320 }, { 1151, 384 },
				{ 1131, 448 }, { 1125, 512 }, { 1118, 576 }, { 1124, 640 }, { 1127, 704 }, { 1106, 768 }, { 1127, 832 },
				{ 1104, 896 }, { 1107, 960 }, { 1107, 1024 } }, Width = 48 },
		},
		BoundsPx = { 40, 70, 1490, 950 }, -- the trees around the edges are outside
		Boss = "KingSlime",
		-- slimes only: Green from the start, Red ones join and become more common
		WaveMix = {
			{ FromRound = 1, Mix = { GreenSlime = 100 } },
			{ FromRound = 3, Mix = { GreenSlime = 80, RedSlime = 20 } },
			{ FromRound = 6, Mix = { GreenSlime = 60, RedSlime = 40 } },
			{ FromRound = 10, Mix = { GreenSlime = 45, RedSlime = 55 } },
		},
	},
	ForestNight = { Name = "Forest (Night)", Color = Color3.fromRGB(90, 190, 150), Ground = Color3.fromRGB(30, 72, 62),
		Image = { File = "ForestNight", Size = { 1856, 1344 }, Tiles = { 2, 2 }, OffsetPx = { 128, 192 }, StudsPerPx = 0.15 },
		PathPx = { { 70, 812 }, { 411, 812 }, { 411, 183 }, { 740, 183 }, { 740, 536 }, { 554, 536 }, { 554, 827 }, { 1044, 827 }, { 1044, 314 }, { 1311, 314 }, { 1311, 602 }, { 1447, 602 } },
		PathWidthPx = 28,
		HillsPx = { { 620, 353, 59 }, { 260, 513, 59 }, { 1183, 464, 59 }, { 867, 673, 59 } },
		BlockedPx = {
			-- the two pine clumps in the middle and the tree stump
			{ Circle = { 833, 304, 45 } },
			{ Circle = { 837, 507, 40 } },
			{ Circle = { 1280, 787, 48 } },
			-- the pond
			{ Rect = { 1227, 113, 1416, 213 } },
		},
		BoundsPx = { 60, 80, 1480, 887 },
		Boss = "BeeQueen",
		-- slimes and zombies, then Flying Eyes from round 5
		WaveMix = {
			{ FromRound = 1, Mix = { GreenSlime = 40, RedSlime = 30, Zombie = 30 } },
			{ FromRound = 5, Mix = { RedSlime = 30, Zombie = 40, FlyingEye = 30 } },
			{ FromRound = 9, Mix = { RedSlime = 25, Zombie = 40, FlyingEye = 35 } },
		},
	},
	Corruption = { Name = "Corruption World", Color = Color3.fromRGB(140, 80, 200), Ground = Color3.fromRGB(96, 58, 138),
		Image = { File = "Corruption", Size = { 1856, 1344 }, Tiles = { 2, 2 }, OffsetPx = { 128, 192 }, StudsPerPx = 0.15 },
		PathPx = { { 87, 216 }, { 386, 216 }, { 386, 525 }, { 192, 525 }, { 192, 806 }, { 638, 806 }, { 638, 354 }, { 936, 354 }, { 936, 756 }, { 1236, 756 }, { 1236, 216 }, { 1443, 216 } },
		PathWidthPx = 28,
		HillsPx = { { 287, 373, 53 }, { 424, 693, 53 }, { 780, 527, 53 }, { 1347, 540, 53 } },
		BlockedPx = {
			-- the two chasms (the bridges are part of the path)
			{ Line = { { 576, 73 }, { 540, 333 }, { 553, 600 }, { 527, 827 }, { 527, 993 } }, Width = 36 },
			{ Line = { { 1187, 60 }, { 1147, 333 }, { 1133, 600 }, { 1127, 800 }, { 1127, 967 } }, Width = 36 },
		},
		BoundsPx = { 73, 113, 1480, 853 },
		Boss = "GiantWorm",
		-- Shadow Slimes, flying Slimers from round 3, tough Dark Mummies from round 6
		WaveMix = {
			{ FromRound = 1, Mix = { ShadowSlime = 100 } },
			{ FromRound = 3, Mix = { ShadowSlime = 70, Slimer = 30 } },
			{ FromRound = 6, Mix = { ShadowSlime = 50, Slimer = 25, DarkMummy = 25 } },
			{ FromRound = 10, Mix = { ShadowSlime = 40, Slimer = 25, DarkMummy = 35 } },
		},
	},
	Crimson = { Name = "Crimson World", Color = Color3.fromRGB(210, 50, 50), Ground = Color3.fromRGB(118, 30, 34),
		Image = { File = "Crimson", Size = { 1856, 1344 }, Tiles = { 2, 2 }, OffsetPx = { 128, 192 }, StudsPerPx = 0.15 },
		PathPx = { { 73, 784 }, { 354, 784 }, { 354, 289 }, { 637, 289 }, { 637, 606 }, { 843, 606 }, { 843, 163 }, { 1154, 163 }, { 1154, 470 }, { 1022, 470 }, { 1022, 830 }, { 1376, 830 }, { 1376, 413 }, { 1451, 407 } },
		PathWidthPx = 30,
		HillsPx = { { 233, 540, 61 }, { 504, 453, 61 }, { 1000, 320, 61 }, { 1227, 687, 61 } },
		BlockedPx = {
			-- the two blood pools
			{ Rect = { 160, 109, 307, 180 } },
			{ Rect = { 1173, 893, 1327, 967 } },
		},
		BoundsPx = { 107, 100, 1493, 887 },
		Boss = "TheBrain",
		-- Crimson Madness and slimes, fast spiders from round 3, mummies from round 6
		WaveMix = {
			{ FromRound = 1, Mix = { CrimsonMadness = 60, CrimsonSlime = 40 } },
			{ FromRound = 3, Mix = { CrimsonMadness = 45, CrimsonSlime = 30, CrimsonSpider = 25 } },
			{ FromRound = 6, Mix = { CrimsonMadness = 35, CrimsonSlime = 20, CrimsonSpider = 25, CrimsonMummy = 20 } },
			{ FromRound = 10, Mix = { CrimsonMadness = 30, CrimsonSlime = 15, CrimsonSpider = 25, CrimsonMummy = 30 } },
		},
	},
	Dungeon = { Name = "Dungeon Entrance (Night)", Color = Color3.fromRGB(130, 145, 255), Ground = Color3.fromRGB(30, 52, 62),
		Image = { File = "Dungeon", Size = { 1856, 1344 }, Tiles = { 2, 2 }, OffsetPx = { 128, 192 }, StudsPerPx = 0.15 },
		PathPx = { { 53, 496 }, { 292, 496 }, { 292, 220 }, { 598, 220 }, { 598, 696 }, { 409, 696 }, { 409, 856 }, { 907, 856 }, { 907, 392 }, { 1209, 392 }, { 1209, 696 }, { 1426, 696 }, { 1426, 251 } },
		PathWidthPx = 32,
		HillsPx = { { 440, 387, 61 }, { 713, 751, 61 }, { 1060, 560, 61 }, { 1320, 387, 61 } },
		BlockedPx = {
			-- the broken pillars inside the walls
			{ Circle = { 1277, 211, 24 } },
			{ Circle = { 1363, 860, 24 } },
			{ Circle = { 127, 813, 24 } },
			{ Circle = { 167, 847, 24 } },
		},
		BoundsPx = { 93, 187, 1500, 880 },
		Boss = "GuardianHead",
		-- Angry Bones and slimes, flying Cursed Skulls from round 3, shielded Armored Bones from round 6
		WaveMix = {
			{ FromRound = 1, Mix = { AngryBones = 60, DungeonSlime = 40 } },
			{ FromRound = 3, Mix = { AngryBones = 45, DungeonSlime = 30, CursedSkull = 25 } },
			{ FromRound = 6, Mix = { AngryBones = 35, DungeonSlime = 20, CursedSkull = 25, ArmoredBones = 20 } },
			{ FromRound = 10, Mix = { AngryBones = 30, DungeonSlime = 15, CursedSkull = 25, ArmoredBones = 30 } },
		},
	},
	Underworld = { Name = "Underworld", Color = Color3.fromRGB(255, 120, 40), Ground = Color3.fromRGB(52, 36, 50),
		Image = { File = "Underworld", Size = { 1856, 1344 }, Tiles = { 2, 2 }, OffsetPx = { 128, 192 }, StudsPerPx = 0.15 },
		PathPx = { { 64, 227 }, { 337, 504 }, { 163, 794 }, { 488, 835 }, { 570, 843 }, { 732, 520 }, { 552, 262 }, { 922, 162 }, { 1124, 431 }, { 933, 711 }, { 1206, 860 }, { 1404, 580 }, { 1288, 348 }, { 1430, 237 } },
		PathWidthPx = 29,
		HillsPx = { { 133, 493, 69 }, { 467, 667, 69 }, { 771, 340, 69 }, { 1211, 573, 69 } },
		BlockedPx = {
			-- the two lava cracks (the bridges are part of the path)
			{ Line = { { 260, 660 }, { 320, 747 }, { 360, 780 }, { 393, 853 }, { 400, 933 } }, Width = 36 },
			{ Line = { { 1200, 113 }, { 1160, 200 }, { 1107, 267 }, { 1093, 347 }, { 1067, 413 }, { 1053, 467 }, { 1013, 533 }, { 993, 573 } }, Width = 36 },
			-- the lava fall
			{ Rect = { 107, 0, 207, 147 } },
		},
		BoundsPx = { 53, 127, 1480, 853 },
		Boss = "Golem",
		-- lava slimes, walking guardians and fast Hellbats; flying guardians from round 4
		WaveMix = {
			{ FromRound = 1, Mix = { LavaSlime = 50, UnderworldGuardian = 30, Hellbat = 20 } },
			{ FromRound = 4, Mix = { LavaSlime = 30, UnderworldGuardian = 30, Hellbat = 25, FlyingGuardian = 15 } },
			{ FromRound = 8, Mix = { LavaSlime = 20, UnderworldGuardian = 30, Hellbat = 25, FlyingGuardian = 25 } },
		},
	},
}

-- Difficulty multiplies enemy health / speed and the stage rewards
Config.DifficultyOrder = { "Normal", "Hard", "Nightmare" }
Config.Difficulties = {
	Normal = { Name = "Normal", Color = Color3.fromRGB(120, 220, 120), Health = 1, Speed = 1, Rewards = 1 },
	Hard = { Name = "Hard", Color = Color3.fromRGB(255, 190, 60), Health = 1.6, Speed = 1.1, Rewards = 1.5 },
	Nightmare = { Name = "Nightmare", Color = Color3.fromRGB(240, 70, 80), Health = 2.5, Speed = 1.2, Rewards = 2.2 },
}

-- Stages. Rounds = 0 means endless (Infinite). Order = position in the stage list of its mode + map.
-- Story stages are the Episodes' stages (made below, see Config.Episodes); they unlock in Order.
-- Rules (optional): EnemyHealth / EnemySpeed (multipliers), StartMoney, Rarities = { Epic = true } (only
--   those rarities can be placed), BossEvery (a boss every N rounds), BossHealth (multiplier),
--   EscortShare (Raid: how much of a normal wave walks with each boss), NoBoss (no boss on the last round).
Config.Stages = {
	Infinite_Meadow = { Mode = "Infinite", Map = "Meadow", Order = 1, Name = "Endless", Difficulty = "Normal", Rounds = 0,
		Rules = { BossEvery = 10 } },
	Challenge_Meadow_Speed = { Mode = "Challenge", Map = "Meadow", Order = 1, Name = "Speed Rush", Difficulty = "Hard", Rounds = 10,
		Rules = { EnemySpeed = 1.5 }, Rewards = 1.3 },
	Challenge_Meadow_Epic = { Mode = "Challenge", Map = "Meadow", Order = 2, Name = "Epic Only", Difficulty = "Normal", Rounds = 12,
		Rules = { Rarities = { Epic = true } }, Rewards = 1.3 },
	Challenge_Meadow_Broke = { Mode = "Challenge", Map = "Meadow", Order = 3, Name = "Low Budget", Difficulty = "Normal", Rounds = 12,
		Rules = { StartMoney = 300 }, Rewards = 1.3 },
	Raid_Meadow_1 = { Mode = "Raid", Map = "Meadow", Order = 1, Name = "Wisp King Raid", Difficulty = "Hard", Rounds = 5,
		Rules = { BossEvery = 1, BossHealth = 0.6, EscortShare = 0.3 }, Rewards = 1.6 },
	-- Twilight Grove: the second map (its own path and hills). A stage can drop units on a clear (#25):
	-- UnitDrops = { Unit = chance }
	Infinite_Grove = { Mode = "Infinite", Map = "Grove", Order = 1, Name = "Endless", Difficulty = "Normal", Rounds = 0,
		Rules = { BossEvery = 10 } },
}

-- ===== Episodes (Story mode, #83) =====
-- An Episode is a run of stages played in order on changing maps (Maps[i] is the map of stages
-- 2i - 1 and 2i). The even stages end with a boss; the odd ones have none. Each stage exists twice:
--   "<Episode>_<NN>"       Normal
--   "<Episode>_<NN>_Hard"  Hard: opens after the last Normal stage is cleared, then in order too
-- Enemies get tougher (HealthStep more per stage) and rewards bigger (RewardStep more per stage).
Config.EpisodeOrder = { "Ep1" }
Config.Episodes = {
	Ep1 = {
		Name = "Episode 1",
		Desc = "From the forest to the Underworld",
		Color = Color3.fromRGB(110, 200, 80),
		Maps = { "Forest", "ForestNight", "Corruption", "Crimson", "Dungeon", "Underworld" },
		Rounds = 15,
		HealthStep = 0.12,  -- enemy health +12 % per stage (stage 12: x2.32)
		RewardStep = 0.08,  -- rewards +8 % per stage...
		BossRewards = 0.2,  -- ...and +20 % more on boss stages
	},
}

-- The id of stage `order` of an Episode (Hard = true: its Hard version)
function Config.EpisodeStageId(episodeId, order, hard)
	return ("%s_%02d%s"):format(episodeId, order, hard and "_Hard" or "")
end

for _, episodeId in ipairs(Config.EpisodeOrder) do
	local ep = Config.Episodes[episodeId]
	for order = 1, #ep.Maps * 2 do
		local boss = order % 2 == 0
		for _, hard in ipairs({ false, true }) do
			Config.Stages[Config.EpisodeStageId(episodeId, order, hard)] = {
				Mode = "Story", Episode = episodeId, Order = order, Hard = hard,
				Map = ep.Maps[(order + 1) // 2], Name = "Stage " .. order,
				Difficulty = hard and "Hard" or "Normal", Rounds = ep.Rounds,
				Rewards = 1 + ep.RewardStep * (order - 1) + (boss and ep.BossRewards or 0),
				Rules = { EnemyHealth = 1 + ep.HealthStep * (order - 1), NoBoss = not boss or nil },
			}
		end
	end
end

Config.DefaultStage = Config.EpisodeStageId("Ep1", 1)

-- Stages of a mode on a map, in Order (Story stages are listed by Episode instead: EpisodeStages)
function Config.StagesFor(mode, map)
	local list = {}
	for id, stage in pairs(Config.Stages) do
		if stage.Mode == mode and stage.Map == map and not stage.Episode then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b) return Config.Stages[a].Order < Config.Stages[b].Order end)
	return list
end

-- The stages of an Episode in order: the Normal ones, or the Hard ones
function Config.EpisodeStages(episodeId, hard)
	local list = {}
	local ep = Config.Episodes[episodeId]
	for order = 1, ep and #ep.Maps * 2 or 0 do
		table.insert(list, Config.EpisodeStageId(episodeId, order, hard))
	end
	return list
end

-- The stage that must be cleared first (nil = always open): the one before it in its Episode; Hard
-- stage 1 needs the last Normal stage
function Config.StageRequirement(stageId)
	local stage = Config.Stages[stageId]
	if not stage or not stage.Episode then return nil end
	if stage.Order > 1 then return Config.EpisodeStageId(stage.Episode, stage.Order - 1, stage.Hard) end
	if stage.Hard then return Config.EpisodeStageId(stage.Episode, #Config.Episodes[stage.Episode].Maps * 2) end
	return nil
end

-- Is the Episode's Hard mode open? (its last Normal stage cleared; `progress` = profile.Progress)
function Config.EpisodeHardOpen(episodeId, progress)
	local ep = Config.Episodes[episodeId]
	return ep ~= nil and progress ~= nil and progress[Config.EpisodeStageId(episodeId, #ep.Maps * 2)] == true
end

-- ===== Lobbies =====
Config.LobbyPrivacy = { "Public", "Friends", "Invite" } -- Public: anyone / matchmaking, Friends: the host's friends, Invite: invited players only

-- ===== Map =====
Config.GroundY = 0
Config.PathTop = 0.4
Config.PathWidth = 10
Config.TowerSpacing = 6        -- minimum distance between two units
Config.DefaultPlaceLimit = 3   -- each unit can be on the map at most this many times per player (a unit can set its own PlaceLimit)
Config.Bounds = { MinX = -116, MaxX = 116, MinZ = -42, MaxZ = 42 }

-- The enemy path (X, Z in studs), from the cave to the castle. When this is set it replaces the parts in
-- Workspace.Waypoints (which only the old, shorter map used). About 550 studs long.
Config.Path = {
	{ -110, -28 }, { -80, -28 }, { -80, 20 }, { -52, 20 }, { -52, -28 }, { -22, -28 }, { -22, 28 }, { 8, 28 },
	{ 8, -28 }, { 38, -28 }, { 38, 20 }, { 66, 20 }, { 66, -28 }, { 94, -28 }, { 94, 0 }, { 112, 0 },
}

-- Hills: raised spots (X, Z, Radius in studs) where only units that can hit Flying enemies (Targets
-- "Air" or "Both") may stand. Every other unit can't be placed on them.
Config.Hills = {
	{ X = -37, Z = 0, Radius = 7 },
	{ X = 23, Z = 0, Radius = 7 },
	{ X = 80, Z = -10, Radius = 6 },
}

-- Maps: paths and hills. Config.Path / Config.Hills above belong to Sunny Meadow; the other maps set
-- theirs here. Config.Path and Config.Hills always point at the CURRENT map's (Config.SetMap).
Config.Maps.Meadow.Path, Config.Maps.Meadow.Hills = Config.Path, Config.Hills
Config.Maps.Grove.Path = {
	{ -110, 30 }, { -70, 30 }, { -70, -30 }, { -30, -30 }, { -30, 10 }, { 10, 10 },
	{ 10, -30 }, { 50, -30 }, { 50, 30 }, { 90, 30 }, { 90, -5 }, { 112, -5 },
}
Config.Maps.Grove.Hills = {
	{ X = -50, Z = 0, Radius = 7 },
	{ X = 30, Z = -10, Radius = 6 },
	{ X = 70, Z = 0, Radius = 6 },
}

-- ===== Painted maps (#84) =====
-- A map with Image is a painting (uploaded in halves, see MapImages) instead of a map drawn in code.
-- Everything on it is given in the painting's pixels (x right, y down, (0, 0) = top left):
--   Image = { File, Size = { w, h }, Tiles = { cols, rows }, OffsetPx = { x, y }, StudsPerPx }
--     File = assets/maps/<File>.png. Tiles = how it is cut for uploading (Roblox shrinks images over
--     1024 px): assets/maps/<File>_1.png, _2.png... left to right, then top to bottom. OffsetPx = added to
--     every coordinate below (the paintings were made bigger around their first version, which the
--     coordinates were measured on). StudsPerPx = how big one painting pixel is in the world (0.15: a
--     1856 px painting is 278 studs wide)
--   PathPx = { { x, y }, ... }   the path's corners, from the spawn to the base
--   PathWidthPx                  how wide the painted path is (units can't stand on it)
--   HillsPx = { { x, y, r } }    the round platforms (only units that hit air stand on them)
--   BlockedPx                    where units can't be placed: { Line = { { x, y }... }, Width } (rivers,
--                                cracks), { Circle = { x, y, r } } (pools), { Rect = { x0, y0, x1, y1 } } (walls)
--   BoundsPx = { x0, y0, x1, y1 }  where units can be placed at all
-- They are turned into studs (Path, Hills, Blocked, Bounds, PathWidth) right below.
Config.DefaultBounds = Config.Bounds
Config.DefaultPathWidth = Config.PathWidth
Config.Blocked = {}

-- Uploaded image ids of the painting tiles (assets/maps/<File>_1.png ... _4.png, in that order). Any "" =
-- not uploaded yet: the map is drawn in code on the painting's path.
Config.MapImages = {
	Forest = { "rbxassetid://131770602453272", "rbxassetid://96109045374151", "rbxassetid://102649844050675", "rbxassetid://83737761827697" },
	ForestNight = { "rbxassetid://94919635373979", "rbxassetid://111124257740112", "rbxassetid://111032113556918", "rbxassetid://74820923331932" },
	Corruption = { "rbxassetid://90741811417888", "rbxassetid://78962551063167", "rbxassetid://101238081547624", "rbxassetid://125667551168691" },
	Crimson = { "rbxassetid://82778811535482", "rbxassetid://120619457216087", "rbxassetid://129699792371989", "rbxassetid://114418785597742" },
	Dungeon = { "rbxassetid://92518930179306", "rbxassetid://74671284069108", "rbxassetid://78120482361735", "rbxassetid://105122005061944" },
	Underworld = { "rbxassetid://102271371707060", "rbxassetid://99132038034780", "rbxassetid://70519427186230", "rbxassetid://81388810426393" },
}

for _, map in pairs(Config.Maps) do
	local img = map.Image
	if img and map.PathPx then
		local s, cx, cy = img.StudsPerPx, img.Size[1] / 2, img.Size[2] / 2
		local ox, oy = (img.OffsetPx or { 0, 0 })[1], (img.OffsetPx or { 0, 0 })[2]
		local function x(v) return (v + ox - cx) * s end
		local function z(v) return (v + oy - cy) * s end
		img.Tiles = img.Tiles or { 2, 1 }
		img.Ids = Config.MapImages[img.File] or {}
		map.Path = {}
		for _, p in ipairs(map.PathPx) do table.insert(map.Path, { x(p[1]), z(p[2]) }) end
		map.Hills = {}
		for _, h in ipairs(map.HillsPx or {}) do table.insert(map.Hills, { X = x(h[1]), Z = z(h[2]), Radius = h[3] * s }) end
		map.Blocked = {}
		for _, b in ipairs(map.BlockedPx or {}) do
			if b.Line then
				local points = {}
				for _, p in ipairs(b.Line) do table.insert(points, Vector2.new(x(p[1]), z(p[2]))) end
				table.insert(map.Blocked, { Line = points, Half = (b.Width or 20) * s / 2 })
			elseif b.Circle then
				table.insert(map.Blocked, { Circle = Vector2.new(x(b.Circle[1]), z(b.Circle[2])), R = b.Circle[3] * s })
			elseif b.Rect then
				table.insert(map.Blocked, { Rect = { MinX = x(b.Rect[1]), MinZ = z(b.Rect[2]), MaxX = x(b.Rect[3]), MaxZ = z(b.Rect[4]) } })
			end
		end
		local bp = map.BoundsPx or { -ox, -oy, img.Size[1] - ox, img.Size[2] - oy }
		map.Bounds = { MinX = x(bp[1]), MinZ = z(bp[2]), MaxX = x(bp[3]), MaxZ = z(bp[4]) }
		map.PathWidth = (map.PathWidthPx or 28) * s
	end
end

-- Is the painted map's image uploaded? (every tile)
function Config.MapHasImage(mapId)
	local img = Config.Maps[mapId] and Config.Maps[mapId].Image
	if not img or not img.Ids or #img.Ids < img.Tiles[1] * img.Tiles[2] then return false end
	for _, id in ipairs(img.Ids) do
		if id == "" then return false end
	end
	return true
end

Config.CurrentMap = "Meadow"

-- ===== Units (towers) =====
-- Each name must match a sprite in ReplicatedStorage.PixelArt.
-- Levels[1] is the stats when placed. Every following entry is a REFINE (in-match upgrade):
--   Cost = price of that refine, Name = shown in the refine panel,
--   Damage / Range / Cooldown = the unit's NEW stats after buying it (Cooldown is shown as SPA, seconds per attack),
--   Ability = optional effect every hit applies from that level on (see Config.DescribeAbility):
--     { Kind = "Burn", Dps = n, Duration = s }  damage over time (money is paid for burn damage too)
--     { Kind = "Slow", Pct = 0.3, Duration = s } walks Pct slower (the line behind it slows down too)
-- PlaceLimit = optional: overrides Config.DefaultPlaceLimit for this unit (copies on the map per player).
-- Targets = what the unit can hit (#63): "Ground" (default), "Both" (a Hybrid: ground and Flying enemies)
--   or "Air" (an anti-air specialist: full damage to Flying enemies, Config.AirGroundDamage of it to
--   ground enemies). Units that can hit Flying enemies may stand on hills. See Config.TargetsOf / RoleOf.
-- Projectile = how its shot is drawn (#47): "Bolt" (default), "Beam", "Kunai", "Fist" or "SlashArc".
-- Limited = true: only drops from a banner that features it (and from stages with UnitDrops).
-- Attack = optional attack shape, on the unit or on an upgrade level (a level keeps the shape of the
--   closest level below it that sets one). Without it the unit hits one enemy ("Single").
--     { Kind = "Splash", Radius = 6, SplashPct = 0.5 }  the target + everyone within Radius studs of it (SplashPct damage)
--     { Kind = "Line", Width = 4, MaxHits = 6 }          a beam to the end of the range through the target
--     { Kind = "Cone", Angle = 70, MaxHits = 4 }         everyone in range inside a cone towards the target
--     { Kind = "Circle", MaxHits = 5 }                    everyone in range around the unit (Radius = optional)
--   The target always takes full damage; MaxHits caps the enemies hit (the ones closest to the castle first).
-- Image = optional: draw the unit from an uploaded image (sprite sheet) instead of its PixelArt grid.
--   Image = {
--     Id = "rbxassetid://123456789",   -- the IMAGE asset id ("" = keep using the PixelArt grid)
--     Size = { 16, 22 },               -- size on screen in art pixels (Herobrine is 14 x 18; 2 art px = 1 stud)
--     FrameSize = { 64, 88 },          -- pixels of ONE frame inside the uploaded file
--     Frames = { Idle = { 0, 0 }, Attack = { 1, 0 } }, -- optional: column / row of each frame in the sheet
--   },
--   Draw the character facing RIGHT (it is mirrored when it faces left). Use a transparent PNG and
--   make FrameSize an exact multiple of Size (e.g. 4x) so the pixels stay sharp.
--   The units below use unitImage: their PNGs are in assets/units/, the ids in Config.UnitImages.
-- Type = optional, what the unit does instead of (or besides) shooting (see Config.UnitTypes): "Farm",
--   "Buffer", "Summoner" or "Wipe". Without it the unit attacks normally.
-- Unobtainable = true: never drops from a banner (Lord Moon: given to developers only).
Config.UnitOrder = { "Herobrine", "Roy", "Slinger", "Zaruto", "Fluffy", "Ichitoe", "FlowerMage", "Skyhunter", "Voidseer", "PuppetNinja", "Longshot", "TrailGuide", "BlastMiner", "StarCaller", "HiveKeeper", "BoneWarden", "MoltenKnight", "EclipseKnight", "LordMoon" }

-- Uploaded image ids ("rbxassetid://...") of the PNGs in assets/units/ (<Name>_4x.png: the character
-- cropped from artifacts/, 4 image pixels per art pixel). "" = not uploaded yet: the grid is drawn.
Config.UnitImages = {
	Voidseer = "rbxassetid://76702300407156",
	Zaruto = "rbxassetid://123140835797676",
	Fluffy = "rbxassetid://116018563884691",
	Ichitoe = "rbxassetid://99880058622124",
	Roy = "rbxassetid://109673376495230",
	FlowerMage = "rbxassetid://114595170403535",
	PuppetNinja = "rbxassetid://113572590772166",
	PuppetNinjaPuppet = "rbxassetid://136682912365586",
	LordMoon = "rbxassetid://107445243878977",
}
-- An Image table for assets/units/<file>_4x.png, drawn `w` x `h` art pixels (the file is 4x that)
local function unitImage(file, w, h)
	return { Id = Config.UnitImages[file] or "", Size = { w, h }, FrameSize = { w * 4, h * 4 } }
end

-- What the non-attacking unit types do (stats per level are in their Levels):
--   Farm      Income = money paid to the owner when each wave ends (when the next round starts)
--   Buffer    Buff = extra damage (0.2 = +20%) for every attacking unit within its Range. Copies of the
--             same Buffer don't stack (the strongest counts); different Buffer units add up. A Buffer
--             whose Damage is above 0 also attacks like a normal unit (Flower Mage: weak pollen shots).
--   Summoner  every Cooldown seconds sends a summon (Config.Summons[unit.Summon]) from the castle back
--             along the path. Damage = the summon's max HP: an enemy it touches takes damage up to the
--             summon's remaining HP, and the summon loses that much. It hits Flying enemies too; no cap.
--   Wipe      every Cooldown seconds, every enemy on the map (Flying and the boss too) is killed
Config.UnitTypes = { Farm = true, Buffer = true, Summoner = true, Wipe = true }

-- Summons walking the path (drawn by the client from workspace.Summons)
Config.Summons = {
	Puppet = { Name = "Puppet", Sprite = "PuppetNinjaPuppet", Speed = 7, Radius = 2 },
	Bee = { Name = "Bees", Sprite = "BeeSummon", Speed = 9, Radius = 1.5 }, -- the Hive Keeper's
}
-- Sprites that are not units but are drawn from an uploaded image (PixelArt looks here too)
Config.Sprites = {
	PuppetNinjaPuppet = { Image = unitImage("PuppetNinjaPuppet", 10, 20) },
}
Config.Units = {
	Herobrine = {
		Rarity = "Rare",
		Cost = 400,
		Targets = "Both", -- Hybrid: hits ground and Flying enemies
		BeamColor = Color3.fromRGB(255, 255, 255),
		Projectile = "Beam",
		Levels = {
			{ Damage = 2, Range = 30, Cooldown = 0.6 },
			{ Cost = 300, Name = "Longer Gaze", Damage = 2, Range = 36, Cooldown = 0.6 },
			{ Cost = 600, Name = "Rapid Gaze", Damage = 3, Range = 36, Cooldown = 0.45 },
			{ Cost = 1200, Name = "Burning Gaze", Damage = 4, Range = 40, Cooldown = 0.35,
				Ability = { Kind = "Burn", Dps = 1, Duration = 2 } },
			{ Cost = 2500, Name = "Ultimate Herobrine", Damage = 6, Range = 46, Cooldown = 0.25,
				Ability = { Kind = "Burn", Dps = 2, Duration = 2.5 } },
		},
	},
	-- Epic, rapid-fire: tiny hits very fast, short range; final refine sets enemies on fire
	Zaruto = {
		Image = unitImage("Zaruto", 10, 26),
		Rarity = "Epic",
		Cost = 600,
		Targets = "Both", -- Hybrid: hits ground and Flying enemies
		BeamColor = Color3.fromRGB(255, 150, 40),
		Projectile = "Kunai",
		Levels = {
			{ Damage = 1, Range = 26, Cooldown = 0.2 },
			{ Cost = 500, Name = "Swift Kunai", Damage = 1, Range = 28, Cooldown = 0.16 },
			{ Cost = 1000, Name = "Clone Rush", Damage = 2, Range = 30, Cooldown = 0.18 },
			{ Cost = 2000, Name = "Spiral Strike", Damage = 3, Range = 32, Cooldown = 0.15 },
			{ Cost = 3800, Name = "Fox Fury", Damage = 3, Range = 34, Cooldown = 0.2,
				Ability = { Kind = "Burn", Dps = 2, Duration = 2 }, Attack = { Kind = "Circle", MaxHits = 5 } },
		},
	},
	-- Epic, long reach: stretchy punches from far away; last refines briefly slow enemies
	Fluffy = {
		Image = unitImage("Fluffy", 12, 26),
		Rarity = "Epic",
		Cost = 600,
		BeamColor = Color3.fromRGB(240, 70, 60),
		Projectile = "Fist",
		Levels = {
			{ Damage = 3, Range = 42, Cooldown = 0.6 },
			{ Cost = 500, Name = "Stretch Punch", Damage = 3, Range = 46, Cooldown = 0.55 },
			{ Cost = 1000, Name = "Rapid Fists", Damage = 4, Range = 48, Cooldown = 0.4 },
			{ Cost = 2000, Name = "Giant Fist", Damage = 7, Range = 50, Cooldown = 0.35,
				Ability = { Kind = "Slow", Pct = 0.15, Duration = 0.6 }, Attack = { Kind = "Splash", Radius = 6, SplashPct = 0.5 } },
			{ Cost = 3800, Name = "Rubber King", Damage = 10, Range = 54, Cooldown = 0.25,
				Ability = { Kind = "Slow", Pct = 0.25, Duration = 1 } },
		},
	},
	-- Epic, heavy hitter: big slow sword swings at short range; great against tough enemies and the boss
	Ichitoe = {
		Image = unitImage("Ichitoe", 19, 26),
		Rarity = "Epic",
		Cost = 600,
		BeamColor = Color3.fromRGB(220, 60, 60),
		Projectile = "SlashArc",
		Levels = {
			{ Damage = 6, Range = 24, Cooldown = 1.0, Attack = { Kind = "Cone", Angle = 60, MaxHits = 3 } },
			{ Cost = 500, Name = "Heavy Slash", Damage = 7, Range = 26, Cooldown = 0.9 },
			{ Cost = 1000, Name = "Crescent Fang", Damage = 10, Range = 30, Cooldown = 0.8 },
			{ Cost = 2000, Name = "Dark Mask", Damage = 16, Range = 32, Cooldown = 0.6 },
			{ Cost = 3800, Name = "Final Release", Damage = 26, Range = 36, Cooldown = 0.6,
				Attack = { Kind = "Cone", Angle = 80, MaxHits = 5 } },
		},
	},
	-- Legendary test unit: strong from the start, about 2.5x Herobrine's damage per second at every level
	Voidseer = {
		Image = unitImage("Voidseer", 12, 26),
		Rarity = "Legendary",
		Cost = 900,
		Targets = "Both", -- Hybrid: hits ground and Flying enemies
		BeamColor = Color3.fromRGB(140, 100, 255),
		Projectile = "Beam",
		Levels = {
			{ Damage = 4, Range = 38, Cooldown = 0.5 },
			{ Cost = 700, Name = "Focused Sight", Damage = 5, Range = 42, Cooldown = 0.45 },
			{ Cost = 1400, Name = "Void Pulse", Damage = 7, Range = 46, Cooldown = 0.38 },
			{ Cost = 2800, Name = "Violet Burst", Damage = 10, Range = 50, Cooldown = 0.3,
				Ability = { Kind = "Slow", Pct = 0.2, Duration = 1 }, Attack = { Kind = "Line", Width = 4, MaxHits = 4 } },
			{ Cost = 5000, Name = "Boundless Void", Damage = 15, Range = 56, Cooldown = 0.2,
				Ability = { Kind = "Slow", Pct = 0.35, Duration = 1.5 }, Attack = { Kind = "Line", Width = 5, MaxHits = 6 } },
		},
	},
	-- Rare farm: no attack; pays its owner Income when each wave ends: about 2/3 of what its
	-- current level cost (placement $300 -> $200 a wave, upgrade 1 $500 -> $330 a wave, ...)
	Roy = {
		Image = unitImage("Roy", 17, 26),
		Rarity = "Rare",
		Type = "Farm",
		Cost = 300,
		PlaceLimit = 2,
		BeamColor = Color3.fromRGB(190, 150, 90),
		Levels = {
			{ Damage = 0, Range = 8, Cooldown = 1, Income = 200 },
			{ Cost = 500, Name = "Bigger Harvest", Damage = 0, Range = 8, Cooldown = 1, Income = 330 },
			{ Cost = 1000, Name = "Second Field", Damage = 0, Range = 8, Cooldown = 1, Income = 670 },
			{ Cost = 2000, Name = "Market Day", Damage = 0, Range = 8, Cooldown = 1, Income = 1330 },
			{ Cost = 4000, Name = "Golden Shovel", Damage = 0, Range = 8, Cooldown = 1, Income = 2670 },
		},
	},
	-- Epic support: every attacking unit in her range deals Buff more damage (shown as a pink ring on the
	-- map), and she throws weak pollen shots herself
	FlowerMage = {
		DisplayName = "Flower Mage",
		Image = unitImage("FlowerMage", 15, 26),
		Rarity = "Epic",
		Type = "Buffer",
		Cost = 500,
		PlaceLimit = 2,
		BeamColor = Color3.fromRGB(255, 150, 200),
		Levels = {
			{ Damage = 1, Range = 16, Cooldown = 1.2, Buff = 0.2 },
			{ Cost = 400, Name = "Blooming Aura", Damage = 1, Range = 18, Cooldown = 1.1, Buff = 0.2 },
			{ Cost = 800, Name = "Sweet Pollen", Damage = 2, Range = 20, Cooldown = 1.1, Buff = 0.25,
				Ability = { Kind = "Slow", Pct = 0.1, Duration = 0.8 } },
			{ Cost = 1600, Name = "Spring Chorus", Damage = 2, Range = 22, Cooldown = 1, Buff = 0.3,
				Ability = { Kind = "Slow", Pct = 0.15, Duration = 1 } },
			{ Cost = 3000, Name = "Eternal Garden", Damage = 3, Range = 26, Cooldown = 0.9, Buff = 0.35,
				Ability = { Kind = "Slow", Pct = 0.2, Duration = 1 } },
		},
	},
	-- Legendary summoner: sends puppets from the castle down the path. Damage = a puppet's max HP
	-- (Range only draws the ring; the puppets go wherever the path goes)
	PuppetNinja = {
		DisplayName = "Puppet Ninja",
		Image = unitImage("PuppetNinja", 11, 26),
		Rarity = "Legendary",
		Type = "Summoner",
		Summon = "Puppet",
		Cost = 900,
		BeamColor = Color3.fromRGB(200, 60, 60),
		Levels = {
			{ Damage = 40, Range = 12, Cooldown = 15 },
			{ Cost = 700, Name = "Chakra Strings", Damage = 60, Range = 12, Cooldown = 15 },
			{ Cost = 1400, Name = "Puppet Army", Damage = 90, Range = 12, Cooldown = 15 },
			{ Cost = 2800, Name = "Iron Puppets", Damage = 140, Range = 12, Cooldown = 15 },
			{ Cost = 5000, Name = "Hundred Puppets", Damage = 200, Range = 12, Cooldown = 15 },
		},
	},
	-- ----- placeholder units (#65): final names, drawings and numbers to come. Their sprites are
	-- recoloured block figures in PixelArt; give them an Image (unitImage) once they are drawn.
	-- Rare, close-range rapid: weak stones thrown very fast at short range
	Slinger = {
		Rarity = "Rare",
		Cost = 350,
		BeamColor = Color3.fromRGB(210, 190, 120),
		Levels = {
			{ Damage = 1, Range = 18, Cooldown = 0.3 },
			{ Cost = 250, Name = "Quick Hands", Damage = 1, Range = 19, Cooldown = 0.24 },
			{ Cost = 500, Name = "Heavy Stones", Damage = 2, Range = 20, Cooldown = 0.26 },
			{ Cost = 1000, Name = "Double Sling", Damage = 2, Range = 22, Cooldown = 0.18 },
			{ Cost = 2000, Name = "Stone Storm", Damage = 3, Range = 24, Cooldown = 0.15 },
		},
	},
	-- Epic anti-air: big hits on Flying enemies, 65% of it on ground enemies
	Skyhunter = {
		Rarity = "Epic",
		Cost = 600,
		Targets = "Air",
		BeamColor = Color3.fromRGB(120, 210, 255),
		Projectile = "Kunai",
		Levels = {
			{ Damage = 6, Range = 34, Cooldown = 0.7 },
			{ Cost = 500, Name = "Hawk Eye", Damage = 8, Range = 38, Cooldown = 0.65 },
			{ Cost = 1000, Name = "Piercing Bolt", Damage = 11, Range = 40, Cooldown = 0.55 },
			{ Cost = 2000, Name = "Wind Cutter", Damage = 16, Range = 44, Cooldown = 0.5,
				Ability = { Kind = "Slow", Pct = 0.2, Duration = 1 } },
			{ Cost = 3800, Name = "Sky Tyrant", Damage = 24, Range = 48, Cooldown = 0.4,
				Ability = { Kind = "Slow", Pct = 0.25, Duration = 1 } },
		},
	},
	-- Mythic sniper: very long range, slow, huge hits; later shots pierce a line of enemies
	Longshot = {
		Rarity = "Mythic",
		Cost = 1200,
		PlaceLimit = 2,
		Targets = "Both",
		BeamColor = Color3.fromRGB(255, 90, 120),
		Projectile = "Beam",
		Levels = {
			{ Damage = 30, Range = 60, Cooldown = 2.4 },
			{ Cost = 1000, Name = "Steady Aim", Damage = 42, Range = 66, Cooldown = 2.2 },
			{ Cost = 2000, Name = "Armor Piercer", Damage = 60, Range = 72, Cooldown = 2,
				Attack = { Kind = "Line", Width = 3, MaxHits = 3 } },
			{ Cost = 4000, Name = "Dead Eye", Damage = 90, Range = 80, Cooldown = 1.8 },
			{ Cost = 7000, Name = "One Shot", Damage = 140, Range = 90, Cooldown = 1.5,
				Attack = { Kind = "Line", Width = 4, MaxHits = 5 } },
		},
	},
	-- Mythic, LIMITED (the Launch banner's featured Mythic; that banner has ended, so no source for now):
	-- heavy splash slashes that set enemies on fire
	-- ===== Episode 1 units (#87): drawn from PixelArt grids; from the banners only =====
	-- Rare, Hybrid: quick arrows at ground and Flying enemies
	TrailGuide = {
		DisplayName = "Trail Guide",
		Rarity = "Rare",
		Cost = 350,
		Targets = "Both",
		BeamColor = Color3.fromRGB(230, 200, 140),
		Levels = {
			{ Damage = 2, Range = 26, Cooldown = 0.55 },
			{ Cost = 300, Name = "Sharp Arrows", Damage = 2, Range = 28, Cooldown = 0.48 },
			{ Cost = 600, Name = "Longbow", Damage = 3, Range = 30, Cooldown = 0.45 },
			{ Cost = 1200, Name = "Twin Arrows", Damage = 4, Range = 32, Cooldown = 0.38 },
			{ Cost = 2400, Name = "Hunter's Volley", Damage = 5, Range = 34, Cooldown = 0.3 },
		},
	},
	-- Rare, splash: bombs that hit a small area; the last refine sets them on fire
	BlastMiner = {
		DisplayName = "Blast Miner",
		Rarity = "Rare",
		Cost = 450,
		BeamColor = Color3.fromRGB(255, 160, 60),
		Levels = {
			{ Damage = 3, Range = 20, Cooldown = 1.1, Attack = { Kind = "Splash", Radius = 4, SplashPct = 0.5 } },
			{ Cost = 350, Name = "Bigger Fuse", Damage = 4, Range = 21, Cooldown = 1 },
			{ Cost = 700, Name = "Double Charge", Damage = 5, Range = 22, Cooldown = 0.95,
				Attack = { Kind = "Splash", Radius = 5, SplashPct = 0.5 } },
			{ Cost = 1400, Name = "Dynamite", Damage = 7, Range = 23, Cooldown = 0.9 },
			{ Cost = 2800, Name = "Mega Blast", Damage = 10, Range = 25, Cooldown = 0.85,
				Ability = { Kind = "Burn", Dps = 1, Duration = 2 }, Attack = { Kind = "Splash", Radius = 6, SplashPct = 0.6 } },
		},
	},
	-- Epic, Hybrid, line: star beams through a row of enemies; the last refine slows them
	StarCaller = {
		DisplayName = "Star Caller",
		Rarity = "Epic",
		Cost = 600,
		Targets = "Both",
		BeamColor = Color3.fromRGB(255, 226, 90),
		Projectile = "Beam",
		Levels = {
			{ Damage = 3, Range = 30, Cooldown = 0.9, Attack = { Kind = "Line", Width = 3, MaxHits = 3 } },
			{ Cost = 500, Name = "Shooting Star", Damage = 4, Range = 32, Cooldown = 0.85 },
			{ Cost = 1000, Name = "Star Lance", Damage = 6, Range = 34, Cooldown = 0.8,
				Attack = { Kind = "Line", Width = 3, MaxHits = 4 } },
			{ Cost = 2000, Name = "Constellation", Damage = 9, Range = 36, Cooldown = 0.75 },
			{ Cost = 3800, Name = "Starfall", Damage = 13, Range = 40, Cooldown = 0.7,
				Ability = { Kind = "Slow", Pct = 0.25, Duration = 1 }, Attack = { Kind = "Line", Width = 4, MaxHits = 6 } },
		},
	},
	-- Epic, Summoner: sends bees back along the path (they hit Flying enemies too)
	HiveKeeper = {
		DisplayName = "Hive Keeper",
		Rarity = "Epic",
		Type = "Summoner",
		Summon = "Bee",
		Cost = 650,
		BeamColor = Color3.fromRGB(250, 200, 40),
		Levels = {
			{ Damage = 20, Range = 12, Cooldown = 8 },
			{ Cost = 500, Name = "Busy Bees", Damage = 30, Range = 12, Cooldown = 7.5 },
			{ Cost = 1000, Name = "Honey Guard", Damage = 45, Range = 12, Cooldown = 7 },
			{ Cost = 2000, Name = "Royal Jelly", Damage = 65, Range = 12, Cooldown = 6.5 },
			{ Cost = 3800, Name = "Swarm", Damage = 90, Range = 12, Cooldown = 6 },
		},
	},
	-- Legendary, Hybrid, support: a chilling pulse around it hits and slows every enemy in range
	BoneWarden = {
		DisplayName = "Bone Warden",
		Rarity = "Legendary",
		Cost = 850,
		PlaceLimit = 2,
		Targets = "Both",
		BeamColor = Color3.fromRGB(120, 255, 150),
		Levels = {
			{ Damage = 2, Range = 18, Cooldown = 1.2, Attack = { Kind = "Circle", MaxHits = 8 },
				Ability = { Kind = "Slow", Pct = 0.2, Duration = 1.2 } },
			{ Cost = 700, Name = "Grave Chill", Damage = 3, Range = 20, Cooldown = 1.1,
				Ability = { Kind = "Slow", Pct = 0.25, Duration = 1.2 } },
			{ Cost = 1400, Name = "Soul Lantern", Damage = 4, Range = 22, Cooldown = 1,
				Ability = { Kind = "Slow", Pct = 0.3, Duration = 1.3 } },
			{ Cost = 2800, Name = "Bone Prison", Damage = 6, Range = 24, Cooldown = 0.9,
				Ability = { Kind = "Slow", Pct = 0.35, Duration = 1.4 } },
			{ Cost = 5000, Name = "Warden's Toll", Damage = 9, Range = 28, Cooldown = 0.8,
				Ability = { Kind = "Slow", Pct = 0.4, Duration = 1.5 } },
		},
	},
	-- Mythic, Limited (the Episode 1 banner): molten sword sweeps in a cone and sets enemies on fire
	MoltenKnight = {
		DisplayName = "Molten Knight",
		Rarity = "Mythic",
		Limited = true,
		Cost = 1200,
		PlaceLimit = 2,
		BeamColor = Color3.fromRGB(255, 120, 40),
		Projectile = "SlashArc",
		Levels = {
			{ Damage = 16, Range = 22, Cooldown = 0.9, Attack = { Kind = "Cone", Angle = 70, MaxHits = 4 },
				Ability = { Kind = "Burn", Dps = 2, Duration = 2 } },
			{ Cost = 1000, Name = "Ember Edge", Damage = 22, Range = 24, Cooldown = 0.85,
				Ability = { Kind = "Burn", Dps = 2, Duration = 2 } },
			{ Cost = 2000, Name = "Lava Cleave", Damage = 32, Range = 26, Cooldown = 0.75,
				Ability = { Kind = "Burn", Dps = 3, Duration = 2.5 } },
			{ Cost = 4000, Name = "Magma Heart", Damage = 46, Range = 28, Cooldown = 0.65,
				Ability = { Kind = "Burn", Dps = 4, Duration = 2.5 }, Attack = { Kind = "Cone", Angle = 90, MaxHits = 6 } },
			{ Cost = 7000, Name = "Molten Wrath", Damage = 66, Range = 30, Cooldown = 0.55,
				Ability = { Kind = "Burn", Dps = 6, Duration = 3 } },
		},
	},
	EclipseKnight = {
		DisplayName = "Eclipse Knight",
		Rarity = "Mythic",
		Limited = true,
		Cost = 1200,
		PlaceLimit = 2,
		BeamColor = Color3.fromRGB(190, 120, 255),
		Projectile = "SlashArc",
		Levels = {
			{ Damage = 14, Range = 26, Cooldown = 0.9, Attack = { Kind = "Splash", Radius = 6, SplashPct = 0.6 } },
			{ Cost = 1000, Name = "Dusk Blade", Damage = 18, Range = 28, Cooldown = 0.85 },
			{ Cost = 2000, Name = "Shadow Step", Damage = 26, Range = 30, Cooldown = 0.7 },
			{ Cost = 4000, Name = "Black Sun", Damage = 38, Range = 32, Cooldown = 0.6,
				Ability = { Kind = "Burn", Dps = 4, Duration = 3 } },
			{ Cost = 7000, Name = "Total Eclipse", Damage = 56, Range = 36, Cooldown = 0.5,
				Ability = { Kind = "Burn", Dps = 6, Duration = 3 }, Attack = { Kind = "Splash", Radius = 9, SplashPct = 0.7 } },
		},
	},
	-- Developer only (Unobtainable, given by GameServer): kills every enemy on the map every 5 seconds
	LordMoon = {
		DisplayName = "Lord Moon",
		Image = unitImage("LordMoon", 27, 30),
		Rarity = "Secret",
		Type = "Wipe",
		Unobtainable = true,
		Cost = 1000,
		PlaceLimit = 1,
		Targets = "Both", -- Hybrid: hits ground and Flying enemies
		BeamColor = Color3.fromRGB(110, 240, 220),
		Levels = {
			{ Damage = 0, Range = 6, Cooldown = 5 },
		},
	},
}

-- The unit's name as shown in the UI, upper case: its DisplayName (e.g. "Flower Mage"), or its key
function Config.DisplayName(unitName)
	local unit = Config.Units[unitName]
	return string.upper(unit and unit.DisplayName or tostring(unitName))
end

-- What a unit does instead of shooting (Config.UnitTypes), or nil for a normal attacking unit
function Config.UnitType(unitName)
	local unit = Config.Units[unitName]
	return unit and unit.Type or nil
end

-- ===== Roles (#63) =====
-- What a unit can hit: "Ground", "Air" or "Both" (see Targets in Config.Units)
Config.AirGroundDamage = 0.65 -- an "Air" unit deals this share of its damage to ground enemies
function Config.TargetsOf(unitName)
	local unit = Config.Units[unitName]
	if not unit then return "Ground" end
	return unit.Targets or "Ground"
end

-- Can the unit hit Flying enemies (and so stand on hills)?
function Config.CanHitAir(unitName)
	return Config.TargetsOf(unitName) ~= "Ground"
end

-- The unit's role tag for cards and panels: its Type (FARM / SUPPORT / SUMMON / WIPE), otherwise what
-- it can hit (GROUND / AIR / HYBRID). Returns the tag and its colour.
Config.RoleColors = {
	GROUND = Color3.fromRGB(190, 200, 224), AIR = Color3.fromRGB(110, 200, 255), HYBRID = Color3.fromRGB(150, 230, 190),
	FARM = Color3.fromRGB(255, 196, 60), SUPPORT = Color3.fromRGB(255, 150, 200), SUMMON = Color3.fromRGB(230, 110, 110),
	WIPE = Color3.fromRGB(110, 240, 220),
}
function Config.RoleOf(unitName)
	local unit = Config.Units[unitName]
	local kind = unit and unit.Type
	local tag = (kind == "Farm" and "FARM") or (kind == "Buffer" and "SUPPORT") or (kind == "Summoner" and "SUMMON")
		or (kind == "Wipe" and "WIPE")
	if not tag then
		local targets = Config.TargetsOf(unitName)
		tag = (targets == "Air" and "AIR") or (targets == "Both" and "HYBRID") or "GROUND"
	end
	return tag, Config.RoleColors[tag]
end

-- One short line about a unit's main stat at refine level `stats` (shop and inventory cards)
function Config.UnitSummary(unitName, stats)
	local kind = Config.UnitType(unitName)
	local function num(v) return (("%.1f"):format(v):gsub("%.0$", "")) end
	if kind == "Farm" then
		return ("INCOME $%d / WAVE"):format(stats.Income or 0)
	elseif kind == "Buffer" then
		return ("BUFF +%d%%  DMG %s"):format(math.floor((stats.Buff or 0) * 100 + 0.5), num(stats.Damage))
	elseif kind == "Summoner" then
		local summon = Config.Summons[(Config.Units[unitName] or {}).Summon or ""]
		return ("%s %s HP  EVERY %ss"):format(string.upper(summon and summon.Name or "SUMMON"), num(stats.Damage), num(stats.Cooldown))
	elseif kind == "Wipe" then
		return ("KILLS ALL EVERY %ss"):format(num(stats.Cooldown))
	end
	return ("DMG %s  RNG %s"):format(num(stats.Damage), num(stats.Range))
end

function Config.GetStats(unitName, level)
	local unit = Config.Units[unitName]
	return unit and unit.Levels[level]
end

-- ===== Rarity =====
-- Every unit in Config.Units needs a Rarity from this list.
--   Short = tag on small cards, Order = sort order (higher = rarer), MaxLevel = account level cap, SellGold = Gold paid when a copy is sold
Config.RarityOrder = { "Rare", "Epic", "Legendary", "Mythic", "Secret" }
Config.Rarities = {
	Rare = { Short = "RARE", Color = Color3.fromRGB(80, 160, 255), Order = 1, MaxLevel = 30, SellGold = 5 },
	Epic = { Short = "EPIC", Color = Color3.fromRGB(180, 90, 255), Order = 2, MaxLevel = 40, SellGold = 15 },
	Legendary = { Short = "LEGEND", Color = Color3.fromRGB(255, 196, 40), Order = 3, MaxLevel = 50, SellGold = 40 },
	Mythic = { Short = "MYTHIC", Color = Color3.fromRGB(255, 70, 110), Order = 4, MaxLevel = 60, SellGold = 100 },
	Secret = { Short = "SECRET", Color = Color3.fromRGB(30, 30, 30), Order = 5, MaxLevel = 60, SellGold = 250 },
}

function Config.RarityOf(unitName)
	local unit = Config.Units[unitName]
	return Config.Rarities[unit and unit.Rarity or "Rare"] or Config.Rarities.Rare
end

-- ===== Unit leveling (account level, kept between stages) =====
-- Separate from Refine: a unit's level is saved on that copy and makes it stronger in every stage.
-- The level cap comes from its rarity (Config.Rarities[r].MaxLevel).
Config.Leveling = {
	XpBase = 20,          -- XP every equipped unit gets when a stage ends...
	XpPerRound = 4,       -- ...plus this much per round reached
	VictoryMult = 2,      -- ...times this on a stage clear (no XP for surrendering)
	XpPerEssence = 10,    -- feeding 1 Wisp Essence gives this much XP
	DamagePerLevel = 0.03, -- +3% damage per level above 1
	RangePerLevel = 0.1,   -- +0.1 range per level above 1...
	MaxRangeBonus = 4,     -- ...up to +4
}

-- XP needed to go from `level` to level + 1
function Config.XpToNext(level)
	return math.floor(20 * level ^ 1.5)
end

function Config.MaxUnitLevel(unitName)
	return Config.RarityOf(unitName).MaxLevel
end

-- Stats of a unit at refine level `refineLevel` (in-match) owned at account level `unitLevel`.
-- Returns a copy of Levels[refineLevel] with Damage / Range scaled (Ability etc. unchanged).
-- mods = optional trait + artifact bonuses (Config.UnitMods): Damage, Range, Speed (less SPA), Money
-- (Money also raises a Farm's Income).
function Config.ScaledStats(unitName, refineLevel, unitLevel, mods)
	local base = Config.GetStats(unitName, refineLevel)
	if not base then return nil end
	local L = Config.Leveling
	local above = math.max(0, (unitLevel or 1) - 1)
	local stats = table.clone(base)
	stats.Damage = base.Damage * (1 + L.DamagePerLevel * above)
	stats.Range = base.Range + math.min(L.RangePerLevel * above, L.MaxRangeBonus)
	if mods then
		stats.Damage *= 1 + (mods.Damage or 0)
		stats.Range *= 1 + (mods.Range or 0)
		stats.Cooldown *= 1 - (mods.Speed or 0)
		if stats.Income then stats.Income = math.floor(stats.Income * (1 + (mods.Money or 0)) + 0.5) end
		stats.Money = mods.Money or 0
	end
	return stats
end

-- The bonuses a placed unit carries (attributes ModDamage / ModRange / ModSpeed / ModMoney set by the server)
function Config.ModsOfModel(model)
	return {
		Damage = model:GetAttribute("ModDamage") or 0, Range = model:GetAttribute("ModRange") or 0,
		Speed = model:GetAttribute("ModSpeed") or 0, Money = model:GetAttribute("ModMoney") or 0,
	}
end

-- Attack shape of a unit at an upgrade level (see Attack in Config.Units). Always returns a table.
local SINGLE = { Kind = "Single" }
function Config.AttackOf(unitName, refineLevel)
	local unit = Config.Units[unitName]
	if not unit then return SINGLE end
	for level = math.min(refineLevel or 1, #unit.Levels), 1, -1 do
		if unit.Levels[level].Attack then return unit.Levels[level].Attack end
	end
	return unit.Attack or SINGLE
end

-- ===== Status effects (#45) =====
-- One entry per effect an Ability can put on an enemy, shared by the server and the client. The server
-- publishes the active ones on the enemy part as the Status attribute: a comma list in StatusOrder,
-- e.g. "Burn,Slow". Color = the effect's colour (sparks, the icon over the enemy, the shot that applies
-- it); Name = the word used in ability texts. A new effect needs an entry here plus its server logic
-- (applyAbility / updateStatus in GameServer).
Config.StatusOrder = { "Burn", "Slow" }
Config.StatusEffects = {
	Burn = { Name = "BURN", Color = Color3.fromRGB(255, 150, 60) },
	Slow = { Name = "SLOW", Color = Color3.fromRGB(110, 210, 255) },
}

-- Short text for an ability, e.g. "BURN 2/S FOR 2.5S" (nil when there is none)
function Config.DescribeAbility(ability)
	if not ability then return nil end
	local function num(v) return (("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", "")) end
	local effect = Config.StatusEffects[ability.Kind]
	local name = effect and effect.Name or string.upper(tostring(ability.Kind))
	if ability.Kind == "Burn" then
		return ("%s %s/S FOR %sS"):format(name, num(ability.Dps), num(ability.Duration))
	elseif ability.Kind == "Slow" then
		return ("%s %d%% FOR %sS"):format(name, math.floor(ability.Pct * 100 + 0.5), num(ability.Duration))
	end
	return name
end

-- How many copies of a unit one player may have on the map at once
function Config.PlaceLimit(unitName)
	local unit = Config.Units[unitName]
	return (unit and unit.PlaceLimit) or Config.DefaultPlaceLimit
end

function Config.MaxLevel(unitName)
	local unit = Config.Units[unitName]
	return unit and #unit.Levels or 0
end

-- ===== Enemy tiers =====
-- The tier an enemy spawns with sets its speed (fixed for its whole life) and its base HP.
-- Health = HP * (1 + HpPerRound * (round - 1)). As it loses health its color steps down through
-- the lower tiers (a tier 4 wisp at half health looks like tier 2). Leaking costs lives equal to
-- the tier it currently shows.
Config.MaxTier = 5
Config.Tiers = {
	[1] = { Color = Color3.fromRGB(220, 60, 60), Speed = 5.5, HP = 1 },
	[2] = { Color = Color3.fromRGB(60, 120, 230), Speed = 6.5, HP = 2 },
	[3] = { Color = Color3.fromRGB(70, 190, 70), Speed = 8, HP = 3 },
	[4] = { Color = Color3.fromRGB(240, 210, 60), Speed = 9, HP = 4 },
	[5] = { Color = Color3.fromRGB(240, 130, 190), Speed = 11, HP = 5 },
}

-- ===== Enemy types =====
-- Every spawned enemy has a tier (colour / base HP / speed, above) AND a type that changes it:
--   Health / Speed = multipliers, Size = how much room it takes in the single-file line,
--   Lives = multiplier on the lives it costs when it reaches the castle,
--   Shield = share of its max HP as a shield that must be broken first (shield damage pays no money),
--   Flying = only Air / Hybrid units (Targets) can hit it; it flies over the line (doesn't queue, nobody queues
--   behind it). Overtakes = walks the path but passes other enemies (no queueing, nobody queues behind it).
--   Sprite = which PixelArt sprite is drawn. Episode monsters have their own colours (the tier still sets
--   their health and speed); Hop = hops along (slimes); Faces = looks the way it walks (the sprite is
--   flipped when it walks left).
Config.EnemyTypes = {
	Wisp = { Name = "Wisp", Sprite = "Wisp", Health = 1, Speed = 1 },
	Runner = { Name = "Runner", Sprite = "Runner", Health = 0.5, Speed = 1.7, Size = 0.8, Overtakes = true },
	Tank = { Name = "Tank", Sprite = "Tank", Health = 3, Speed = 0.6, Size = 1.3, Lives = 2 },
	Shielded = { Name = "Shielded", Sprite = "Wisp", Health = 1, Speed = 0.9, Shield = 0.5 },
	Flying = { Name = "Flyer", Sprite = "Flyer", Health = 0.8, Speed = 1.2, Flying = true },
	-- Episode 1 monsters (#86)
	GreenSlime = { Name = "Green Slime", Sprite = "GreenSlime", Health = 1, Speed = 1, Hop = true },
	RedSlime = { Name = "Red Slime", Sprite = "RedSlime", Health = 2, Speed = 0.8, Size = 1.1, Hop = true },
	Zombie = { Name = "Zombie", Sprite = "Zombie", Health = 3, Speed = 0.6, Size = 1.3, Lives = 2, Faces = true },
	FlyingEye = { Name = "Flying Eye", Sprite = "FlyingEye", Health = 0.8, Speed = 1.2, Flying = true, Faces = true },
	-- Corruption World (stages 5-6)
	ShadowSlime = { Name = "Shadow Slime", Sprite = "ShadowSlime", Health = 1.3, Speed = 1, Hop = true },
	Slimer = { Name = "Slimer", Sprite = "Slimer", Health = 0.9, Speed = 1.2, Flying = true },
	DarkMummy = { Name = "Dark Mummy", Sprite = "DarkMummy", Health = 3.2, Speed = 0.6, Size = 1.3, Lives = 2, Faces = true },
	-- Crimson World (stages 7-8)
	CrimsonMadness = { Name = "Crimson Madness", Sprite = "CrimsonMadness", Health = 1.2, Speed = 1, Faces = true },
	CrimsonSlime = { Name = "Crimson Slime", Sprite = "CrimsonSlime", Health = 1.5, Speed = 0.9, Hop = true },
	CrimsonSpider = { Name = "Crimson Spider", Sprite = "CrimsonSpider", Health = 0.6, Speed = 1.7, Size = 0.8, Overtakes = true, Faces = true },
	-- Dungeon Entrance (stages 9-10)
	AngryBones = { Name = "Angry Bones", Sprite = "AngryBones", Health = 1.3, Speed = 1, Faces = true },
	ArmoredBones = { Name = "Armored Bones", Sprite = "ArmoredBones", Health = 2, Speed = 0.7, Size = 1.1, Shield = 0.5, Faces = true },
	DungeonSlime = { Name = "Dungeon Slime", Sprite = "DungeonSlime", Health = 1.6, Speed = 0.85, Hop = true },
	CursedSkull = { Name = "Cursed Skull", Sprite = "CursedSkull", Health = 0.7, Speed = 1.3, Flying = true, Faces = true },
	-- Underworld (stages 11-12)
	UnderworldGuardian = { Name = "Underworld Guardian", Sprite = "GuardianWalk", Health = 2.5, Speed = 0.8, Size = 1.2, Lives = 2, Faces = true },
	FlyingGuardian = { Name = "Flying Guardian", Sprite = "GuardianFly", Health = 1.5, Speed = 1.1, Flying = true, Faces = true },
	LavaSlime = { Name = "Lava Slime", Sprite = "LavaSlime", Health = 1.8, Speed = 0.9, Hop = true },
	Hellbat = { Name = "Hellbat", Sprite = "Hellbat", Health = 0.5, Speed = 1.8, Size = 0.7, Flying = true, Faces = true },
	CrimsonMummy = { Name = "Crimson Mummy", Sprite = "CrimsonMummy", Health = 3.5, Speed = 0.55, Size = 1.3, Lives = 2, Faces = true },
}

-- Which types a wave is made of: the last entry whose FromRound <= the round is used.
-- Mix = { Type = weight }. Endless stages keep using the last entry. A map can have its own
-- (Config.Maps[id].WaveMix), and a stage its own (Config.Stages[id].WaveMix); this one is the default.
Config.WaveMix = {
	{ FromRound = 1, Mix = { Wisp = 100 } },
	{ FromRound = 3, Mix = { Wisp = 80, Runner = 20 } },
	{ FromRound = 5, Mix = { Wisp = 60, Runner = 20, Tank = 20 } },
	{ FromRound = 7, Mix = { Wisp = 45, Runner = 20, Tank = 15, Shielded = 20 } },
	{ FromRound = 9, Mix = { Wisp = 35, Runner = 20, Tank = 15, Shielded = 15, Flying = 15 } },
}

-- A random enemy type for round r, weighted by `waveMix` (default Config.WaveMix)
function Config.EnemyTypeFor(r, rng, waveMix)
	waveMix = waveMix or Config.WaveMix
	local mix = waveMix[1].Mix
	for _, entry in ipairs(waveMix) do
		if r >= entry.FromRound then mix = entry.Mix end
	end
	local names, total = {}, 0
	for name, weight in pairs(mix) do
		if Config.EnemyTypes[name] then
			table.insert(names, name)
			total += weight
		end
	end
	table.sort(names) -- the same order every time, so a seeded roll is repeatable
	local roll = (rng and rng:NextNumber() or math.random()) * total
	local last = names[1] or "Wisp"
	for _, name in ipairs(names) do
		last = name
		roll -= mix[name]
		if roll <= 0 then return name end
	end
	return last
end

-- The wave mix a stage uses: its own, its map's, or the default
function Config.WaveMixFor(stageId)
	local stage = Config.Stages[stageId or ""]
	if stage and stage.WaveMix then return stage.WaveMix end
	local map = stage and Config.Maps[stage.Map]
	return map and map.WaveMix or Config.WaveMix
end

-- ===== Boss =====
-- A boss walks the path at the end of its round. If it reaches the castle it costs its remaining
-- health in lives (so 100+ health = instant defeat). Each map can have its own (Config.Maps[id].Boss,
-- or a stage's own Boss); the others get the Wisp King.
--   Health / Speed = its stats (before the stage's multipliers), Scale = how much bigger its sprite is
--   drawn, Color = its sparks, Sprite = the PixelArt sprite (the Wisp King is a wisp in Color), Hop =
--   hops along like a slime, Lift = art pixels it hovers above its shadow (it can still be hit by every unit),
--   Segments = { Sprite, Count, Gap }: a body drawn trailing behind it along the way it came (Count pieces,
--   Gap studs apart; only looks, the head is what gets hit)
Config.Bosses = {
	WispKing = {
		Name = "Wisp King", Health = 200, Speed = 3.6, Scale = 2.4, Sprite = "Wisp",
		Color = Color3.fromRGB(150, 70, 220),
	},
	-- Episode 1 (#86)
	KingSlime = {
		Name = "King Slime", Health = 220, Speed = 3.2, Scale = 2.2, Sprite = "KingSlime", Hop = true,
		Color = Color3.fromRGB(80, 150, 245),
	},
	BeeQueen = {
		Name = "Bee Queen", Health = 260, Speed = 4.2, Scale = 2, Sprite = "BeeQueen", Lift = 5,
		Color = Color3.fromRGB(250, 200, 40),
	},
	GiantWorm = {
		Name = "Giant Worm", Health = 320, Speed = 3.8, Scale = 1.7, Sprite = "WormHead",
		Segments = { Sprite = "WormBody", Count = 6, Gap = 4.5 },
		Color = Color3.fromRGB(170, 200, 40),
	},
	TheBrain = {
		Name = "The Brain", Health = 380, Speed = 3.4, Scale = 1.8, Sprite = "TheBrain", Lift = 6,
		Color = Color3.fromRGB(232, 120, 140),
	},
	GuardianHead = {
		Name = "Guardian Head", Health = 450, Speed = 3.6, Scale = 2, Sprite = "GuardianHead", Lift = 7,
		Color = Color3.fromRGB(222, 218, 180),
	},
	-- the Episode's last boss: slow, very tough
	Golem = {
		Name = "Golem", Health = 600, Speed = 3, Scale = 2.2, Sprite = "Golem",
		Color = Color3.fromRGB(255, 170, 60),
	},
}
Config.Boss = Config.Bosses.WispKing -- the default boss
Config.Boss.Round = Config.TotalRounds

-- The boss a stage ends with: its own, its map's, or the Wisp King. Returns its id and definition.
function Config.BossFor(stageId)
	local stage = Config.Stages[stageId or ""]
	local map = stage and Config.Maps[stage.Map]
	local id = (stage and stage.Boss) or (map and map.Boss) or "WispKing"
	if not Config.Bosses[id] then id = "WispKing" end
	return id, Config.Bosses[id]
end

-- ===== Inventory / rewards =====
-- Items players can collect (shown in the inventory, saved in profile.Items). Add new ones here, then
-- hand them out from Config.Rewards or from any server script with PlayerData.AddItem(player, key, amount).
--   Kind = "Material" (crafting / upgrade resource) or "Consumable" (used up by an action)
Config.Materials = {
	WispEssence = { Name = "Wisp Essence", Kind = "Material", Color = Color3.fromRGB(110, 220, 130), Desc = "Dropped by wisps. Used for upgrades later." },
	VoidCrystal = { Name = "Void Crystal", Kind = "Material", Color = Color3.fromRGB(170, 90, 240), Desc = "Dropped by the Wisp King boss." },
	TraitStone = { Name = "Trait Stone", Kind = "Consumable", Color = Color3.fromRGB(120, 200, 255), Desc = "Rolls a new trait for a unit (TRAIT ROLL)." },
	GuaranteedTrait = { Name = "Guaranteed Trait", Kind = "Consumable", Color = Color3.fromRGB(255, 196, 40), Desc = "Rolls a TOP trait for a unit (TRAIT ROLL). From the shop, or a very rare Nightmare drop." },
}
Config.MaterialOrder = { "WispEssence", "VoidCrystal", "TraitStone", "GuaranteedTrait" }

-- ===== Traits and trait rolling (#20) =====
-- Every unit copy has one trait slot (profile.Units[uid].Trait = a key below, or nil). TRAIT ROLL uses
-- one Trait Stone to roll a new one on the server (weighted by Weight; no pity, no guarantees).
-- Effects: Damage / Range = +share, Speed = -share of SPA, Money = +share of the money its hits pay
-- (team share). Tier 3+ is a top trait (shown in gold / pink).
Config.TraitOrder = { "Sharp1", "Sharp2", "Sharp3", "Swift1", "Swift2", "Swift3", "Eagle1", "Eagle2", "Eagle3", "Greedy", "Overlord" }
Config.Traits = {
	Sharp1 = { Name = "Sharp I", Weight = 30, Tier = 1, Damage = 0.05 },
	Sharp2 = { Name = "Sharp II", Weight = 15, Tier = 2, Damage = 0.10 },
	Sharp3 = { Name = "Sharp III", Weight = 6, Tier = 3, Damage = 0.15 },
	Swift1 = { Name = "Swift I", Weight = 30, Tier = 1, Speed = 0.04 },
	Swift2 = { Name = "Swift II", Weight = 15, Tier = 2, Speed = 0.08 },
	Swift3 = { Name = "Swift III", Weight = 6, Tier = 3, Speed = 0.12 },
	Eagle1 = { Name = "Eagle I", Weight = 30, Tier = 1, Range = 0.06 },
	Eagle2 = { Name = "Eagle II", Weight = 15, Tier = 2, Range = 0.12 },
	Eagle3 = { Name = "Eagle III", Weight = 6, Tier = 3, Range = 0.18 },
	Greedy = { Name = "Greedy", Weight = 4, Tier = 3, Money = 0.15 },
	Overlord = { Name = "Overlord", Weight = 1, Tier = 4, Damage = 0.25, Range = 0.10 },
}
Config.TraitTierColors = {
	[1] = Color3.fromRGB(190, 200, 224), [2] = Color3.fromRGB(110, 200, 255),
	[3] = Color3.fromRGB(255, 196, 40), [4] = Color3.fromRGB(255, 70, 110),
}
-- Guaranteed Trait (#26): a roll that uses a Guaranteed Trait item instead of a Trait Stone only picks
-- traits of this tier or better (same weights between them). The item is sold in the shop and drops
-- with GuaranteedTraitDrop chance when a stage of one of these difficulties is cleared.
Config.GuaranteedTraitMinTier = 3
Config.GuaranteedTraitDrop = { Chance = 0.0005, Difficulties = { Nightmare = true } }

-- ===== Artifacts (#21) =====
-- An artifact sits in a unit copy's artifact slot (profile.Units[uid].Artifact = artifact id;
-- profile.Artifacts[id] = { Id, Rarity, Stat, Value, Obtained }). It has a rarity and one main stat;
-- Value = Stats[stat].Base x Rarities[rarity].Mult. Dropped at the end of a stage (see Drops).
Config.Artifacts = {
	RarityOrder = { "Common", "Rare", "Epic", "Legendary" },
	Rarities = {
		Common = { Weight = 60, Mult = 1, Color = Color3.fromRGB(190, 200, 224), ScrapGold = 2 },
		Rare = { Weight = 28, Mult = 1.6, Color = Color3.fromRGB(80, 160, 255), ScrapGold = 5 },
		Epic = { Weight = 10, Mult = 2.4, Color = Color3.fromRGB(180, 90, 255), ScrapGold = 12 },
		Legendary = { Weight = 2, Mult = 3.5, Color = Color3.fromRGB(255, 196, 40), ScrapGold = 30 },
	},
	StatOrder = { "Damage", "Range", "Speed", "Money" },
	Stats = {
		Damage = { Name = "DAMAGE", Base = 0.04 }, -- +4% damage (Common) ... +14% (Legendary)
		Range = { Name = "RANGE", Base = 0.04 },
		Speed = { Name = "SPEED", Base = 0.03 },   -- -3% SPA
		Money = { Name = "MONEY", Base = 0.05 },   -- +5% money from its hits
	},
	Drops = { Boss = 0.35, Clear = 0.15 }, -- chance per stage: the boss was killed / the stage was cleared
	MaxOwned = 100,
}

-- Combined trait + artifact bonuses of one unit copy: { Damage, Range, Speed, Money } (shares, 0 = none).
-- `artifacts` = the owner's profile.Artifacts (nil = ignore artifacts).
function Config.UnitMods(unit, artifacts)
	local mods = { Damage = 0, Range = 0, Speed = 0, Money = 0 }
	local trait = unit and Config.Traits[unit.Trait or ""]
	if trait then
		for k in pairs(mods) do mods[k] += trait[k] or 0 end
	end
	local artifact = unit and artifacts and artifacts[unit.Artifact or ""]
	if artifact and mods[artifact.Stat] then mods[artifact.Stat] += artifact.Value end
	return mods
end

-- "+10% DMG  -4% SPA" style text for a set of mods (a trait, an artifact, or both)
function Config.DescribeMods(mods)
	local parts = {}
	local function pct(v) return math.floor(v * 1000 + 0.5) / 10 end
	if (mods.Damage or 0) ~= 0 then table.insert(parts, ("+%s%% DMG"):format(pct(mods.Damage))) end
	if (mods.Range or 0) ~= 0 then table.insert(parts, ("+%s%% RNG"):format(pct(mods.Range))) end
	if (mods.Speed or 0) ~= 0 then table.insert(parts, ("-%s%% SPA"):format(pct(mods.Speed))) end
	if (mods.Money or 0) ~= 0 then table.insert(parts, ("+%s%% MONEY"):format(pct(mods.Money))) end
	return table.concat(parts, "  ")
end

-- ===== Daily rewards (#29) =====
-- A 7-day cycle; the day is the UTC day (os.time() // 86400, server only). Each claim moves one day on.
-- Missing a day only pauses the streak: the next claim is the next day of the cycle. Gamepasses don't
-- change the rewards.
Config.Daily = {
	Rewards = {
		{ Gems = 100 },
		{ Items = { WispEssence = 20 } },
		{ Gems = 150 },
		{ Items = { TraitStone = 1 } },
		{ Gems = 200 },
		{ Items = { VoidCrystal = 2 } },
		{ Gems = 300, Items = { TraitStone = 2 } },
	},
}

-- ===== Index: characters and artifacts ever owned =====
-- profile.Index = { Units = { [unitName] = time }, Artifacts = { ["Rarity_Stat"] = time }, Claimed = { [rewardId] = true } }
-- Everything the player has ever owned stays in it, even after it is sold / scrapped. Secret and Limited
-- units are listed on their own (SPECIAL) and don't count toward the normal milestones.
Config.Index = {
	UnitReward = { Gems = 100 },                                    -- per normal unit
	MilestoneEvery = 5,                                             -- every N normal units...
	MilestoneReward = { Gems = 1000, Items = { TraitStone = 5 } },  -- ...also gives this
	SpecialReward = { Gems = 500, Items = { TraitStone = 5 } },     -- per Secret / Limited unit
	ArtifactSets = { -- all the stats of one artifact rarity
		Common = { Gems = 100 },
		Rare = { Gems = 150 },
		Epic = { Items = { TraitStone = 2 } },
		Legendary = { Gems = 500, Items = { TraitStone = 3 } },
	},
}

-- Is the unit in the SPECIAL index (Secret or Limited)?
function Config.IsSpecialUnit(unitName)
	local unit = Config.Units[unitName]
	return unit ~= nil and (unit.Rarity == "Secret" or unit.Limited == true)
end

-- The index key of an artifact
function Config.ArtifactKey(rarity, stat)
	return rarity .. "_" .. stat
end

-- How many normal units / special units are discovered
function Config.IndexCounts(index)
	local normal, special = 0, 0
	for _, name in ipairs(Config.UnitOrder) do
		if index.Units[name] then
			if Config.IsSpecialUnit(name) then special += 1 else normal += 1 end
		end
	end
	return normal, special
end

-- How many stats of artifact rarity `rarity` are discovered
function Config.ArtifactSetCount(index, rarity)
	local n = 0
	for _, stat in ipairs(Config.Artifacts.StatOrder) do
		if index.Artifacts[Config.ArtifactKey(rarity, stat)] then n += 1 end
	end
	return n
end

-- The rewards that can be claimed now: { { Id, Reward } } (used by the server and the INDEX screen)
function Config.IndexClaimable(index)
	local I = Config.Index
	local list = {}
	local function add(id, reward)
		if not index.Claimed[id] then table.insert(list, { Id = id, Reward = reward }) end
	end
	for _, name in ipairs(Config.UnitOrder) do
		if index.Units[name] then
			add("unit:" .. name, Config.IsSpecialUnit(name) and I.SpecialReward or I.UnitReward)
		end
	end
	local normal = Config.IndexCounts(index)
	for n = I.MilestoneEvery, normal, I.MilestoneEvery do
		add("milestone:" .. n, I.MilestoneReward)
	end
	for _, rarity in ipairs(Config.Artifacts.RarityOrder) do
		if I.ArtifactSets[rarity] and Config.ArtifactSetCount(index, rarity) >= #Config.Artifacts.StatOrder then
			add("set:" .. rarity, I.ArtifactSets[rarity])
		end
	end
	return list
end

-- ===== Quests =====
-- The same quests every day / week. They reset at midnight in Thailand (UTC+7): daily every night, weekly
-- on the night to Monday. Rewards not claimed before the reset are lost.
-- Kind = what counts: "Clears", "Kills" (the team's), "Bosses", "Summons", or "All" = every other quest
-- of the same list completed. Saved as
--   profile.Quests[period] = { Period, Progress = { [Kind] = n }, Claimed = { [Id] = true } }
Config.Quests = {
	ResetOffset = 7 * 3600,
	Order = { "Daily", "Weekly" },
	Daily = {
		{ Id = "Clears", Kind = "Clears", Goal = 3, Text = "Clear 3 stages", Reward = { Gems = 100 } },
		{ Id = "Kills", Kind = "Kills", Goal = 300, Text = "Defeat 300 enemies", Reward = { Gems = 100 } },
		{ Id = "Bosses", Kind = "Bosses", Goal = 1, Text = "Defeat a boss", Reward = { Gems = 100 } },
		{ Id = "Summons", Kind = "Summons", Goal = 5, Text = "Summon 5 times", Reward = { Gems = 100 } },
		{ Id = "All", Kind = "All", Goal = 4, Text = "Complete every daily quest", Reward = { Gems = 100 } },
	},
	Weekly = {
		{ Id = "Clears", Kind = "Clears", Goal = 20, Text = "Clear 20 stages", Reward = { Gems = 600 } },
		{ Id = "Kills", Kind = "Kills", Goal = 3000, Text = "Defeat 3,000 enemies", Reward = { Gems = 600 } },
		{ Id = "Bosses", Kind = "Bosses", Goal = 10, Text = "Defeat 10 bosses", Reward = { Gems = 600 } },
		{ Id = "Summons", Kind = "Summons", Goal = 30, Text = "Summon 30 times", Reward = { Items = { TraitStone = 4 } } },
		{ Id = "All", Kind = "All", Goal = 4, Text = "Complete every weekly quest", Reward = { Items = { TraitStone = 4 } } },
	},
}

-- The number of the current day / week at unix time `now`, and the unix time it ends
function Config.QuestPeriod(period, now)
	local offset = Config.Quests.ResetOffset
	local day = (now + offset) // 86400
	if period == "Daily" then return day, (day + 1) * 86400 - offset end
	local week = (day + 3) // 7 -- day 0 (1 Jan 1970) was a Thursday: weeks start on Monday
	return week, (week * 7 + 4) * 86400 - offset
end

-- Where a quest stands: progress (capped at its goal), whether it's complete, whether it's claimed.
-- Progress from an older day / week counts as none.
function Config.QuestStatus(quests, period, quest, now)
	local saved = quests and quests[period]
	if not saved or saved.Period ~= Config.QuestPeriod(period, now) then return 0, false, false end
	local n = 0
	if quest.Kind == "All" then
		for _, other in ipairs(Config.Quests[period]) do
			if other.Kind ~= "All" and (saved.Progress[other.Kind] or 0) >= other.Goal then n += 1 end
		end
	else
		n = saved.Progress[quest.Kind] or 0
	end
	return math.min(n, quest.Goal), n >= quest.Goal, saved.Claimed[quest.Id] == true
end

-- ===== Shop / Robux (#22) =====
-- Id = the gamepass / developer product id from create.roblox.com. 0 = not made yet: the shop shows it
-- but its buy button is off. Products are granted by GameServer's ProcessReceipt (saved before it says yes).
--   Passes: VIP (summons cost VipSummonDiscount less, a gold VIP tag next to the player's name),
--           Speed3 (x3 game speed: the host of the stage needs the pass; while its Id is 0 x3 is free),
--           DropRate2 (stage materials x DropRateMult), Storage (+StorageBonus unit storage),
--           AutoTrait (AUTO ROLL on the TRAIT ROLL screen: rolls until a chosen trait comes out).
--   Products: Gems / Items = what one purchase gives; Unit = a rarity: one random unit of it;
--     OneTime = can only be bought once (profile.Flags[key]);
--     OfferDays = only offered during the player's first N days (Stats.FirstJoin), and it pops up once
--     per session after their first stage clear.
Config.Monetization = {
	PassOrder = { "VIP", "Speed3", "DropRate2", "Storage", "AutoTrait" },
	Passes = {
		VIP = { Id = 0, Name = "VIP", Robux = 299, Desc = "-20% summon cost, gold VIP name tag" },
		Speed3 = { Id = 0, Name = "x3 Speed", Robux = 149, Desc = "Run your stages at x3 speed (the host needs it)" },
		DropRate2 = { Id = 0, Name = "x2 Drop Rate", Robux = 299, Desc = "Double materials from stages" },
		AutoTrait = { Id = 0, Name = "Auto Trait Roll", Robux = 199, Desc = "Keeps rolling until you get a trait you picked" },
		Storage = { Id = 0, Name = "+100 Storage", Robux = 99, Desc = "Keep 100 more units" },
	},
	ProductOrder = { "StarterPack", "Gems100", "Gems550", "Gems1200", "Gems2600", "Gems7000", "TraitStones5", "GuaranteedTrait1", "GuaranteedTrait5" },
	Products = {
		StarterPack = { Id = 0, Name = "Starter Pack", Robux = 199, OneTime = true, OfferDays = 7, Gems = 1000,
			Items = { TraitStone = 5, GuaranteedTrait = 1 }, Unit = "Epic" },
		Gems100 = { Id = 0, Name = "100 Gems", Robux = 25, Gems = 100 },
		Gems550 = { Id = 0, Name = "550 Gems", Robux = 125, Gems = 550 },
		Gems1200 = { Id = 0, Name = "1,200 Gems", Robux = 250, Gems = 1200 },
		Gems2600 = { Id = 0, Name = "2,600 Gems", Robux = 500, Gems = 2600 },
		Gems7000 = { Id = 0, Name = "7,000 Gems", Robux = 1200, Gems = 7000 },
		TraitStones5 = { Id = 0, Name = "5 Trait Stones", Robux = 99, Items = { TraitStone = 5 } },
		GuaranteedTrait1 = { Id = 0, Name = "Guaranteed Trait", Robux = 149, Items = { GuaranteedTrait = 1 } },
		GuaranteedTrait5 = { Id = 0, Name = "5 Guaranteed Traits", Robux = 599, Items = { GuaranteedTrait = 5 } },
	},
	VipSummonDiscount = 0.2, -- VIP: summons cost 20% less
	StorageBonus = 100,
	DropRateMult = 2,        -- x2 Drop Rate: stage materials (Wisp Essence, Void Crystal) times this
	Speed3Option = 3,        -- the game speed the x3 Speed pass unlocks
}

-- Is this product offered to a player whose profile is `profile` at unix time `now`? (a one-time
-- product that was bought, or an OfferDays product after those days, is not)
function Config.ProductOffered(key, profile, now)
	local product = Config.Monetization.Products[key]
	if not product then return false end
	if product.OneTime and profile and profile.Flags and profile.Flags[key] then return false end
	if product.OfferDays and profile and profile.Stats and profile.Stats.FirstJoin then
		return now - profile.Stats.FirstJoin < product.OfferDays * 86400
	end
	return true
end

-- Can a stage hosted by `host` (a Player) run at game speed `speed`? x3 needs the x3 Speed pass once
-- that pass exists (Id ~= 0); until then every speed is free.
function Config.SpeedAllowed(speed, host)
	local M = Config.Monetization
	if speed ~= M.Speed3Option or M.Passes.Speed3.Id == 0 then return true end
	return host ~= nil and host:GetAttribute("Pass_Speed3") == true
end

-- ===== Gold shop (#50) =====
-- What Gold (from selling units and scrapping artifacts) buys. Gold is never sold for Robux.
Config.GoldShopOrder = { "WispEssence10", "VoidCrystal1", "TraitStone1" }
Config.GoldShop = {
	WispEssence10 = { Name = "10 Wisp Essence", Gold = 20, Items = { WispEssence = 10 } },
	VoidCrystal1 = { Name = "Void Crystal", Gold = 60, Items = { VoidCrystal = 1 } },
	TraitStone1 = { Name = "Trait Stone", Gold = 150, Items = { TraitStone = 1 } },
}

-- Gems for `count` pulls (1 or 10) on a banner; VIP pays VipSummonDiscount less (rounded down)
function Config.SummonCost(bannerId, count, isVip)
	local banner = Config.Banners[bannerId]
	if not banner then return nil end
	local cost = count == 10 and banner.Cost10 or banner.Cost
	if isVip then cost = math.floor(cost * (1 - Config.Monetization.VipSummonDiscount)) end
	return cost
end

-- the product key and table for a developer product id (nil if unknown)
function Config.ProductById(id)
	for key, product in pairs(Config.Monetization.Products) do
		if product.Id ~= 0 and product.Id == id then return key, product end
	end
	return nil
end

-- These accounts (UserIds) get one copy of every unit they don't own yet each time they join,
-- Unobtainable ones (Lord Moon) included. For the team's own testing.
Config.AllUnitsUserIds = {
	[2366317550] = "AlphaboCG13",
	[152511219] = "FayMasterGame",
}

-- every new player starts with these units: { UnitName = copies }
Config.StarterUnits = { Herobrine = 1 }
Config.StarterGems = 300
-- Gold: earned by selling units (Config.Rarities[r].SellGold) and scrapping artifacts. Never sold for
-- Robux. Spent in the Gold shop (Config.GoldShop).
Config.GoldColor = Color3.fromRGB(255, 196, 60)
Config.MaxUnitsOwned = 150   -- unit storage; summons are refused once it is full
Config.LoadoutSlots = 6      -- equipped units: only these show up in the in-match shop (keys 1-6)
-- Studio play tests only: every player gets one copy of each of these units if they don't own one yet
Config.StudioGrantUnits = { "Voidseer", "Zaruto", "Fluffy", "Ichitoe" }

-- rewards when a stage ends (granted by the server)
Config.Rewards = {
	VictoryGems = 150,
	DefeatGems = 20,
	GemsPerRound = 5,       -- extra gems for every round reached (any result except surrender)
	EssenceBase = 10,       -- Wisp Essence for clearing the stage
	KillsPerEssence = 8,    -- ...plus 1 Wisp Essence per this many enemies defeated
	BossCrystals = 1,       -- Void Crystals when the boss is defeated
}

-- ===== Summon banners =====
-- A pull first rolls a RARITY (Rates, in %), then a unit of that rarity:
--   * the pool of a rarity = every unit with that Rarity, except Limited units (Limited = true in
--     Config.Units), which only drop from a banner that features them
--   * Featured = { Rarity = "UnitName" }: when that rarity is rolled, the featured unit is picked RateUp
--     of the time (0.5 = 50%); otherwise a random unit of that rarity
--   * a rarity without any unit in its pool (no Mythic units yet) is skipped and its share is spread
--     over the other rarities
-- Pity = { Rarity = N }: the Nth pull in a row without that rarity (or a better one) is guaranteed to
-- give it. Counters are per banner and per player and reset when that rarity (or better) drops.
-- StartsAt / EndsAt: unix time (UTC). Leave them out for a banner that is always on.
Config.BannerOrder = { "Episode1", "Launch", "Standard" }
Config.Banners = {
	-- Episode 1 (#87): its new units, Bone Warden and Molten Knight rated up. Molten Knight is Limited
	-- (only here); no end date while Episode 1 is the newest Episode
	Episode1 = {
		Name = "Forest to Underworld",
		Color = Color3.fromRGB(255, 140, 50),
		Cost = 100, Cost10 = 900,
		Rates = { Rare = 65, Epic = 28, Legendary = 6.5, Mythic = 0.5 },
		Featured = { Legendary = "BoneWarden", Mythic = "MoltenKnight" },
		RateUp = 0.5,
		Pity = { Legendary = 50, Mythic = 300 },
	},
	Standard = {
		Name = "Standard Summon",
		Color = Color3.fromRGB(90, 170, 255),
		Cost = 100, Cost10 = 900,
		Rates = { Rare = 71, Epic = 24, Legendary = 5 },
		Pity = { Legendary = 60 },
	},
	Launch = {
		Name = "Void Awakening",
		Color = Color3.fromRGB(150, 100, 255),
		StartsAt = 1793491200, EndsAt = 1796083200, -- 1 Nov 2026 - 1 Dec 2026 (UTC)
		Cost = 100, Cost10 = 900,
		Rates = { Rare = 65, Epic = 28, Legendary = 6.5, Mythic = 0.5 },
		Featured = { Legendary = "Voidseer", Mythic = "EclipseKnight" }, -- Eclipse Knight is Limited: only here
		RateUp = 0.5,
		Pity = { Legendary = 50, Mythic = 300 },
	},
}
Config.DefaultBanner = "Episode1"
Config.DebugSummonSim = false -- Studio: print a 10,000-pull simulation of every banner when the server starts

-- Is the banner open at unix time `now`?
function Config.BannerActive(bannerId, now)
	local banner = Config.Banners[bannerId]
	if not banner then return false end
	return (not banner.StartsAt or now >= banner.StartsAt) and (not banner.EndsAt or now < banner.EndsAt)
end

-- Units that can drop for `rarity` on this banner (sorted by name)
function Config.BannerPool(bannerId, rarity)
	local banner = Config.Banners[bannerId]
	local featured = banner and banner.Featured or {}
	local list = {}
	for name, unit in pairs(Config.Units) do
		if unit.Rarity == rarity and not unit.Unobtainable and (not unit.Limited or featured[rarity] == name) then
			table.insert(list, name)
		end
	end
	table.sort(list)
	return list
end

-- The banner's real chances, rarest first: { { Rarity, Chance (0-1), Units = { { Name, Chance } } } }.
-- Rarities with an empty pool are left out and the rest scaled up to 100%.
function Config.BannerRates(bannerId)
	local banner = Config.Banners[bannerId]
	if not banner then return {} end
	local rows, total = {}, 0
	for rarity, percent in pairs(banner.Rates) do
		local pool = Config.BannerPool(bannerId, rarity)
		if #pool > 0 and percent > 0 then
			table.insert(rows, { Rarity = rarity, Weight = percent, Pool = pool })
			total += percent
		end
	end
	table.sort(rows, function(a, b) return Config.Rarities[a.Rarity].Order > Config.Rarities[b.Rarity].Order end)
	for _, row in ipairs(rows) do
		row.Chance = row.Weight / total
		row.Units = {}
		local featured = banner.Featured and banner.Featured[row.Rarity]
		for _, name in ipairs(row.Pool) do
			local share
			if featured and #row.Pool > 1 then
				local rateUp = banner.RateUp or 0.5
				share = name == featured and rateUp or (1 - rateUp) / (#row.Pool - 1)
			else
				share = 1 / #row.Pool
			end
			table.insert(row.Units, { Name = name, Chance = row.Chance * share })
		end
	end
	return rows
end

-- ===== Path helpers =====
-- The path is Config.Path; without it, the parts named "1", "2", "3"... inside Workspace.Waypoints.
local cachedPath

function Config.GetPath()
	if cachedPath then return cachedPath end
	if Config.Path then
		cachedPath = {}
		for _, xz in ipairs(Config.Path) do
			table.insert(cachedPath, Vector3.new(xz[1], Config.GroundY, xz[2]))
		end
		return cachedPath
	end
	local folder = workspace:WaitForChild("Waypoints", 10)
	if not folder then return {} end
	local list = {}
	for _, p in ipairs(folder:GetChildren()) do
		local n = tonumber(p.Name)
		if n and p:IsA("BasePart") then
			table.insert(list, { n = n, pos = p.Position })
		end
	end
	table.sort(list, function(a, b) return a.n < b.n end)
	local result = {}
	for _, e in ipairs(list) do
		table.insert(result, Vector3.new(e.pos.X, Config.GroundY, e.pos.Z))
	end
	cachedPath = result
	return result
end

-- Makes `mapId` the current map: Config.Path / Config.Hills (and so GetPath, DistanceToPath, HillAt and
-- CanPlace) are that map's from now on. Returns false for an unknown map.
function Config.SetMap(mapId)
	local map = Config.Maps[mapId]
	if not map or not map.Path then return false end
	Config.CurrentMap = mapId
	Config.Path = map.Path
	Config.Hills = map.Hills or {}
	Config.Blocked = map.Blocked or {}
	Config.Bounds = map.Bounds or Config.DefaultBounds
	Config.PathWidth = map.PathWidth or Config.DefaultPathWidth
	cachedPath = nil
	return true
end

local function distToSegment(p, a, b)
	local p2 = Vector2.new(p.X, p.Z)
	local a2 = Vector2.new(a.X, a.Z)
	local ab = Vector2.new(b.X, b.Z) - a2
	local lenSq = ab:Dot(ab)
	local t = 0
	if lenSq > 0 then
		t = math.clamp((p2 - a2):Dot(ab) / lenSq, 0, 1)
	end
	return (p2 - (a2 + ab * t)).Magnitude
end

function Config.DistanceToPath(pos)
	local path = Config.GetPath()
	local best = math.huge
	for i = 1, #path - 1 do
		best = math.min(best, distToSegment(pos, path[i], path[i + 1]))
	end
	return best
end

-- The hill (Config.Hills) under this spot, or nil
function Config.HillAt(pos)
	for _, hill in ipairs(Config.Hills or {}) do
		if Vector2.new(pos.X - hill.X, pos.Z - hill.Z).Magnitude <= hill.Radius then return hill end
	end
	return nil
end

-- Can unit `unitName` be placed at this spot? Returns true, or false + reason.
-- (unitName = nil skips the hill rule.)
-- Is this spot inside one of the map's no-place areas (Config.Blocked: river, chasm, pool, wall)?
function Config.BlockedAt(pos)
	local p = Vector2.new(pos.X, pos.Z)
	for _, b in ipairs(Config.Blocked or {}) do
		if b.Line then
			for i = 1, #b.Line - 1 do
				local a, c = b.Line[i], b.Line[i + 1]
				local ab = c - a
				local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
				if (a + ab * t - p).Magnitude <= b.Half then return true end
			end
		elseif b.Circle then
			if (p - b.Circle).Magnitude <= b.R then return true end
		elseif b.Rect then
			local r = b.Rect
			if p.X >= r.MinX and p.X <= r.MaxX and p.Y >= r.MinZ and p.Y <= r.MaxZ then return true end
		end
	end
	return false
end

function Config.CanPlace(pos, towersFolder, unitName)
	local b = Config.Bounds
	if not (pos.X >= b.MinX and pos.X <= b.MaxX and pos.Z >= b.MinZ and pos.Z <= b.MaxZ) then
		return false, "Out of bounds"
	end
	if Config.DistanceToPath(pos) < Config.PathWidth / 2 + 2.5 then
		return false, "Too close to the path"
	end
	if Config.BlockedAt(pos) then
		return false, "Units can't be placed there"
	end
	local unit = unitName and Config.Units[unitName]
	if unit and not Config.CanHitAir(unitName) and Config.HillAt(pos) then
		return false, "Only units that can hit air can stand on hills"
	end
	if towersFolder then
		local p2 = Vector2.new(pos.X, pos.Z)
		for _, t in ipairs(towersFolder:GetChildren()) do
			if t:IsA("Model") then
				local tp = t:GetPivot().Position
				if (Vector2.new(tp.X, tp.Z) - p2).Magnitude < Config.TowerSpacing then
					return false, "Too close to another unit"
				end
			end
		end
	end
	return true
end

return Config
