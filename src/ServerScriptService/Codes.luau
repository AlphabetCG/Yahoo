-- Codes (#28): the promo codes players can redeem in the CODES screen.
-- This list lives on the server only (never in ReplicatedStorage), so players can't read it.
-- PlayerData.RedeemCode does the checks: case-insensitive, trimmed, once per account
-- (profile.Codes), Expires, MinStages, and at most PerMinute tries a minute per player.
--
--   CODE = {
--     Rewards = { Gems = n, Items = { TraitStone = n, ... } },  -- like a daily reward (Config.Materials keys)
--     Expires = 1798761600,   -- optional: unix time (UTC) after which the code stops working
--     MinStages = 1,          -- optional: stages the player must have cleared first
--   }
-- Keys must be UPPER CASE (what the player types is upper-cased before the lookup).

local Codes = {}

Codes.PerMinute = 5

Codes.List = {
	BITFENDERS = { Rewards = { Gems = 200 } },
	WELCOME = { Rewards = { Gems = 100, Items = { WispEssence = 20 } } },
	TRAITS = { Rewards = { Items = { TraitStone = 2 } }, MinStages = 1 },
}

return Codes
