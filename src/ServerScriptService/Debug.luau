-- Debug (#34): Studio-only commands for testing. GameServer only loads this in Studio
-- (RunService:IsStudio()), so none of it exists in the live game.
--
-- Two ways to run a command:
--   * in the game chat:        /gems 1000
--   * in the server command bar (or any server script):
--         game.ServerStorage.Debug:Invoke("gems", 1000)            -- for the first player
--         game.ServerStorage.Debug:Invoke("gems", 1000, "Name")    -- for that player
--
-- Commands:
--   gems n            adds n Gems (negative takes them away)
--   gold n            adds n Gold
--   item Key n        adds n of a Config.Materials item (e.g. item TraitStone 5)
--   unit Name [n]     adds n copies of a unit (Config.Units key)
--   quest Kind n      adds quest progress (Clears, Kills, Bosses or Summons)
--   money n           adds n in-stage money
--   round n           jumps to round n of the running stage
--   boss              jumps to the round the boss appears on
--   stage StageId     ends the running stage and starts that one (Match place), e.g. stage Story_Grove_1
--   sim [n] [Banner]  simulates n summons (default 10,000) and prints the rarity distribution
--   mapdebug          shows / hides the map's path, platforms and no-place areas over it
--   economy           prints every player's stage income by source
--   help              lists the commands

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Banners = require(script.Parent:WaitForChild("Banners"))

local Debug = {}

-- hooks = { SetRound(n) -> ok, err; BossRound() -> n or nil; Economy(); GiveMoney(player, n) } from GameServer
function Debug.init(PlayerData, hooks)
	local commands = {}
	local order = {}
	local function command(name, usage, run)
		commands[name] = { Usage = usage, Run = run }
		table.insert(order, name)
	end

	command("gems", "gems n", function(player, n)
		n = tonumber(n)
		if not n then return "Usage: gems n" end
		return PlayerData.AddGems(player, n) and ("%+d Gems for %s"):format(n, player.Name) or "No profile yet"
	end)
	command("gold", "gold n", function(player, n)
		n = tonumber(n)
		if not n then return "Usage: gold n" end
		return PlayerData.AddGold(player, n) and ("%+d Gold for %s"):format(n, player.Name) or "No profile yet"
	end)
	command("item", "item Key n", function(player, key, n)
		n = tonumber(n) or 1
		if not Config.Materials[key or ""] then
			local keys = {}
			for _, k in ipairs(Config.MaterialOrder) do table.insert(keys, k) end
			return "Unknown item. Items: " .. table.concat(keys, ", ")
		end
		return PlayerData.AddItem(player, key, n) and ("%+d %s for %s"):format(n, key, player.Name) or "No profile yet"
	end)
	command("unit", "unit Name [n]", function(player, name, n)
		n = math.clamp(tonumber(n) or 1, 1, 50)
		if not Config.Units[name or ""] then return "Unknown unit. Units: " .. table.concat(Config.UnitOrder, ", ") end
		return PlayerData.AddUnit(player, name, n) and ("%d x %s for %s"):format(n, name, player.Name) or "Unit storage is full"
	end)
	command("quest", "quest Kind n", function(player, kind, n)
		if not table.find({ "Clears", "Kills", "Bosses", "Summons" }, kind) then return "Usage: quest Clears|Kills|Bosses|Summons n" end
		n = tonumber(n) or 1
		return PlayerData.AddQuestProgress(player, kind, n) and ("%+d %s for %s"):format(n, kind, player.Name) or "No profile yet"
	end)
	command("money", "money n", function(player, n)
		n = tonumber(n)
		if not n then return "Usage: money n" end
		hooks.GiveMoney(player, n)
		return ("%+d money for %s"):format(n, player.Name)
	end)
	command("round", "round n", function(_, n)
		n = tonumber(n)
		if not n or n < 1 then return "Usage: round n" end
		local ok, err = hooks.SetRound(math.floor(n))
		return ok and ("Jumping to round %d"):format(n) or tostring(err)
	end)
	command("stage", "stage StageId", function(_, stageId)
		local ok, err = hooks.StartStage(stageId or "")
		if ok then return "Starting " .. stageId end
		local ids = {}
		for id in pairs(Config.Stages) do table.insert(ids, id) end
		table.sort(ids)
		return tostring(err) .. ". Stages: " .. table.concat(ids, ", ")
	end)
	command("boss", "boss", function()
		local r = hooks.BossRound()
		if not r then return "This stage has no boss ahead" end
		local ok, err = hooks.SetRound(r)
		return ok and ("Jumping to the boss round (%d)"):format(r) or tostring(err)
	end)
	command("sim", "sim [n] [Banner]", function(_, n, bannerId)
		n = math.clamp(tonumber(n) or 10000, 1, 1000000)
		local list = Config.Banners[bannerId or ""] and { bannerId } or Config.BannerOrder
		for _, id in ipairs(list) do Banners.simulate(id, n) end
		return ("Simulated %d summons on %s (see the Output)"):format(n, table.concat(list, ", "))
	end)
	command("mapdebug", "mapdebug", function()
		workspace:SetAttribute("MapDebug", not workspace:GetAttribute("MapDebug"))
		return "Map overlay " .. (workspace:GetAttribute("MapDebug") and "ON" or "OFF")
	end)
	command("economy", "economy", function()
		hooks.Economy()
		return "Economy printed (see the Output)"
	end)
	command("help", "help", function()
		local lines = {}
		for _, name in ipairs(order) do table.insert(lines, commands[name].Usage) end
		return "Debug commands: " .. table.concat(lines, "  |  ")
	end)

	local function run(player, name, ...)
		local entry = commands[string.lower(tostring(name or ""))]
		if not entry then return "Unknown command. Try: help" end
		if not player then return "No player in the server" end
		local ok, result = pcall(entry.Run, player, ...)
		local text = ok and tostring(result) or ("Error: " .. tostring(result))
		print("[Debug] " .. text)
		return text
	end

	-- 1. the command bar: game.ServerStorage.Debug:Invoke("gems", 1000 [, "PlayerName"])
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "Debug"
	bindable.OnInvoke = function(name, ...)
		local args = table.pack(...)
		local player = Players:GetPlayers()[1]
		-- a trailing player name picks who the command is for
		if args.n > 0 and typeof(args[args.n]) == "string" and Players:FindFirstChild(args[args.n]) then
			player = Players:FindFirstChild(args[args.n])
			args.n -= 1
		end
		return run(player, name, table.unpack(args, 1, args.n))
	end
	bindable.Parent = ServerStorage

	-- 2. the chat: /gems 1000
	for _, name in ipairs(order) do
		local chatCommand = Instance.new("TextChatCommand")
		chatCommand.Name = "Debug_" .. name
		chatCommand.PrimaryAlias = "/" .. name
		chatCommand.Triggered:Connect(function(source, message)
			local player = Players:GetPlayerByUserId(source.UserId)
			local words = string.split(message, " ")
			table.remove(words, 1) -- the alias itself
			run(player, name, table.unpack(words))
		end)
		chatCommand.Parent = TextChatService
	end
end

return Debug
