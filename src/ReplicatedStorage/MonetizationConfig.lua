-- MonetizationConfig (ModuleScript, ReplicatedStorage)
-- Game passes and Robux products.
--
-- HOW TO TURN THEM ON:
--   1. Go to create.roblox.com > your game > Monetization > Passes (or Developer Products).
--   2. Create the pass/product, set a price, copy its ID.
--   3. Paste the ID below. Anything left at Id = 0 is hidden from the STORE.

return {
	GamePasses = {
		{
			Key = "DoubleXP",
			Id = 0,
			Name = "2x XP",
			Description = "Double XP from everything, forever.",
		},
		{
			Key = "DoubleYen",
			Id = 0,
			Name = "2x Yen",
			Description = "Double Yen from curses and players, forever.",
		},
		{
			Key = "VIP",
			Id = 0,
			Name = "VIP",
			Description = "+25% XP and Yen, double daily rewards and a VIP tag.",
		},
	},

	DevProducts = {
		{ Key = "ClanSpins5", Id = 0, Name = "5 Clan Spins", Rewards = { ClanSpins = 5 } },
		{ Key = "CTSpins5", Id = 0, Name = "5 CT Spins", Rewards = { CTSpins = 5 } },
		{ Key = "ClanSpins25", Id = 0, Name = "25 Clan Spins", Rewards = { ClanSpins = 25 } },
		{ Key = "CTSpins25", Id = 0, Name = "25 CT Spins", Rewards = { CTSpins = 25 } },
		{ Key = "Yen5000", Id = 0, Name = "5,000 Yen", Rewards = { Yen = 5000 } },
		{ Key = "Yen25000", Id = 0, Name = "25,000 Yen", Rewards = { Yen = 25000 } },
	},

	-- What each pass does (multipliers stack)
	PassBonuses = {
		DoubleXP = { XPGain = 2 },
		DoubleYen = { YenGain = 2 },
		VIP = { XPGain = 1.25, YenGain = 1.25 },
	},
}
