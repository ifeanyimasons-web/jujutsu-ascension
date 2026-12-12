-- DailyConfig (ModuleScript, ReplicatedStorage)
-- Daily login rewards. Claim once a day (resets at midnight UTC).
-- Miss a day and the streak goes back to Day 1. After the last day it starts over.

return {
	Rewards = {
		{ Yen = 200 },
		{ Items = { ["Healing Talisman"] = 3 } },
		{ Yen = 500, Items = { ["Cursed Energy Vial"] = 2 } },
		{ ClanSpins = 1, CTSpins = 1 },
		{ Items = { ["XP Scroll"] = 1 } },
		{ Yen = 1000, Items = { ["Fortune Charm"] = 1 } },
		{ ClanSpins = 2, CTSpins = 2, Yen = 1500 },
	},
	VIPMultiplier = 2, -- VIP game pass owners get double Yen and items
}
