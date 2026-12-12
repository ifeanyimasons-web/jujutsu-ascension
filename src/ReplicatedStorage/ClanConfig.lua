-- ClanConfig (ModuleScript) — put in ReplicatedStorage
-- All clans and their grades. Edit names, descriptions and chances here.

local ClanConfig = {}

-- Starting spins are set in ProgressionConfig

-- Chance is a percent; they should add up to 100.
ClanConfig.Rarities = {
	{ Name = "Grade 4", Chance = 50, Color = Color3.fromRGB(170, 170, 170) },
	{ Name = "Grade 3", Chance = 25, Color = Color3.fromRGB(90, 210, 110) },
	{ Name = "Grade 2", Chance = 13, Color = Color3.fromRGB(80, 160, 255) },
	{ Name = "Grade 1", Chance = 8, Color = Color3.fromRGB(170, 90, 255) },
	{ Name = "Special Grade", Chance = 2.9, Color = Color3.fromRGB(255, 200, 60) },
	{ Name = "Disaster Grade", Chance = 0.8, Color = Color3.fromRGB(255, 110, 30) },
	{ Name = "Calamity Grade", Chance = 0.3, Color = Color3.fromRGB(255, 40, 60) },
}

-- Clans in the same grade have an equal chance of being picked.
-- Each clan's real bonus is in CombatConfig.ClanBonuses; keep the description in sync.
ClanConfig.Clans = {
	-- Maki secretly evolves to get stronger later. Don't put that in her description.
	{ Name = "Maki", Rarity = "Grade 4", Description = "Superhuman strength" },

	{ Name = "Mai", Rarity = "Grade 3", Description = "+15% gun damage" },

	{ Name = "Panda", Rarity = "Grade 2", Description = "+20% max health" },

	{ Name = "Megumi", Rarity = "Grade 1", Description = "+20% summon damage" },
	{ Name = "Nobara", Rarity = "Grade 1", Description = "+15% ranged damage" },
	{ Name = "Todo", Rarity = "Grade 1", Description = "+20% M1 damage" },
	{ Name = "Mei Mei", Rarity = "Grade 1", Description = "+25% Yen from kills" },
	{ Name = "Nanami", Rarity = "Grade 1", Description = "Overtime: stronger at low HP" },
	{ Name = "Inumaki", Rarity = "Grade 1", Description = "+20% cursed energy regen" },

	{ Name = "Geto", Rarity = "Special Grade", Description = "+25% summon damage, +10% CE" },
	{ Name = "Yuki", Rarity = "Special Grade", Description = "+15% technique damage" },
	{ Name = "Hakari", Rarity = "Special Grade", Description = "8% chance to heal on hit" },
	{ Name = "Yuta", Rarity = "Special Grade", Description = "+50% max CE, +20% CE regen" },

	{ Name = "Hanami", Rarity = "Disaster Grade", Description = "-15% damage taken" },
	{ Name = "Dagon", Rarity = "Disaster Grade", Description = "+15% summon, +10% ranged damage" },
	{ Name = "Jogo", Rarity = "Disaster Grade", Description = "+15% technique damage" },
	{ Name = "Mahito", Rarity = "Disaster Grade", Description = "Heal 10% of damage dealt" },

	{ Name = "Gojo", Rarity = "Calamity Grade", Description = "-25% CE cost, +30% CE regen" },
	{ Name = "Sukuna", Rarity = "Calamity Grade", Description = "+20% technique, +10% M1 damage" },
	{ Name = "Itadori", Rarity = "Calamity Grade", Description = "+15% M1, 8% Black Flash chance" },
}

function ClanConfig.GetRarity(rarityName)
	for _, rarity in ClanConfig.Rarities do
		if rarity.Name == rarityName then
			return rarity
		end
	end
	return nil
end

function ClanConfig.GetClan(clanName)
	for _, clan in ClanConfig.Clans do
		if clan.Name == clanName then
			return clan
		end
	end
	return nil
end

return ClanConfig
