-- Shop: Robux purchases (#22, SPECIFICATION.md §6.0).
--   * Developer products (Config.Monetization.Products): one ProcessReceipt handler. A receipt is granted
--     once (profile.Purchases[PurchaseId]) and only acknowledged after the profile has been saved
--     (PlayerData.GrantPurchase); otherwise Roblox is told NotProcessedYet and retries later.
--   * Gamepasses (Config.Monetization.Passes): ownership is checked on join (with retries) and when a
--     purchase finishes, and shown as player attributes Pass_<Key> = true for the UI and the rules.
--   * Compliance: players whose policy restricts paid random items get PaidRandomRestricted = true;
--     the shop hides Gems for them (Gems buy summons, which are random).
-- Ids of 0 mean "not made yet" and are skipped.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Shop = {}

-- UserOwnsGamePassAsync with a few retries (it can fail when the web is slow)
local function ownsPass(player, passId)
	for attempt = 1, 3 do
		local ok, owns = pcall(function() return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId) end)
		if ok then return owns end
		task.wait(attempt)
	end
	return false
end

local function checkPlayer(player)
	for key, pass in pairs(Config.Monetization.Passes) do
		if pass.Id ~= 0 and ownsPass(player, pass.Id) then player:SetAttribute("Pass_" .. key, true) end
	end
	local ok, info = pcall(function() return PolicyService:GetPolicyInfoForPlayerAsync(player) end)
	-- when the policy can't be read, play it safe and treat paid random items as restricted
	player:SetAttribute("PaidRandomRestricted", not ok or (info and info.ArePaidRandomItemsRestricted) == true)
end

function Shop.init(PlayerData)
	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		local key = Config.ProductById(receipt.ProductId)
		if not player or not key then return Enum.ProductPurchaseDecision.NotProcessedYet end
		if not PlayerData.WaitForProfile(player, 30) then return Enum.ProductPurchaseDecision.NotProcessedYet end
		local ok, granted = pcall(PlayerData.GrantPurchase, player, receipt.PurchaseId, key, receipt.CurrencySpent)
		if ok and granted then return Enum.ProductPurchaseDecision.PurchaseGranted end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then return end
		for key, pass in pairs(Config.Monetization.Passes) do
			if pass.Id ~= 0 and pass.Id == passId then player:SetAttribute("Pass_" .. key, true) end
		end
	end)

	Players.PlayerAdded:Connect(function(player) task.spawn(checkPlayer, player) end)
	for _, player in ipairs(Players:GetPlayers()) do task.spawn(checkPlayer, player) end
end

return Shop
