-- CTConfig (ModuleScript) — put in ReplicatedStorage
-- All cursed techniques and their grades. Edit names, descriptions and chances here.

local CTConfig = {}

CTConfig.StartingSpins = 10 -- CT spins a brand new player gets (separate from clan spins)

-- Chance is a percent; they should add up to 100.
CTConfig.Rarities = {
	{ Name = "Grade 4", Chance = 50, Color = Color3.fromRGB(170, 170, 170) },
	{ Name = "Grade 3", Chance = 25, Color = Color3.fromRGB(90, 210, 110) },
	{ Name = "Grade 2", Chance = 13, Color = Color3.fromRGB(80, 160, 255) },
	{ Name = "Grade 1", Chance = 8, Color = Color3.fromRGB(170, 90, 255) },
	{ Name = "Special Grade", Chance = 2.9, Color = Color3.fromRGB(255, 200, 60) },
	{ Name = "Disaster Grade", Chance = 0.8, Color = Color3.fromRGB(255, 110, 30) },
	{ Name = "Calamity Grade", Chance = 0.3, Color = Color3.fromRGB(255, 40, 60) },
}

-- Techniques in the same grade have an equal chance of being picked.
-- "User" shows in the side list; "Description" shows in the middle when you get it.
CTConfig.Techniques = {
	-- Maki has no cursed technique; she secretly evolves to get stronger later. Keep that out of the description.
	{ Name = "Heavenly Restriction", Rarity = "Grade 4", User = "Maki", Description = "No cursed energy, but superhuman strength" },

	{ Name = "Construction", Rarity = "Grade 3", User = "Mai", Description = "Create bullets and objects from cursed energy" },

	{ Name = "Panda Cores", Rarity = "Grade 2", User = "Panda", Description = "Switch between Panda, Gorilla and Triceratops cores" },

	{ Name = "Ten Shadows", Rarity = "Grade 1", User = "Megumi", Description = "Summon shadow shikigami like Divine Dogs" },
	{ Name = "Straw Doll", Rarity = "Grade 1", User = "Nobara", Description = "Hammer, nails and Resonance" },
	{ Name = "Boogie Woogie", Rarity = "Grade 1", User = "Todo", Description = "Clap to swap places with anyone" },
	{ Name = "Black Bird Manipulation", Rarity = "Grade 1", User = "Mei Mei", Description = "Control crows and Bird Strike" },
	{ Name = "Ratio", Rarity = "Grade 1", User = "Nanami", Description = "Force a critical weak point at 7:3" },
	{ Name = "Cursed Speech", Rarity = "Grade 1", User = "Inumaki", Description = "Commands like Stop, Blast Away and Crush" },

	{ Name = "Cursed Spirit Manipulation", Rarity = "Special Grade", User = "Geto", Description = "Absorb curses and command them" },
	{ Name = "Copy", Rarity = "Special Grade", User = "Yuta", Description = "Copy techniques and summon Rika" },
	{ Name = "Star Rage", Rarity = "Special Grade", User = "Yuki", Description = "Add massive weight to every hit" },
	{ Name = "Idle Death Gamble", Rarity = "Special Grade", User = "Hakari", Description = "Hit the jackpot for endless cursed energy" },

	{ Name = "Disaster Flames", Rarity = "Disaster Grade", User = "Jogo", Description = "Ember insects and Maximum Meteor" },
	{ Name = "Disaster Plants", Rarity = "Disaster Grade", User = "Hanami", Description = "Cursed buds, roots and flower fields" },
	{ Name = "Disaster Tides", Rarity = "Disaster Grade", User = "Dagon", Description = "Floods and swarms of water shikigami" },
	{ Name = "Idle Transfiguration", Rarity = "Disaster Grade", User = "Mahito", Description = "Reshape souls and bodies" },

	{ Name = "Limitless", Rarity = "Calamity Grade", User = "Gojo", Description = "Infinity, Blue, Red and Hollow Purple" },
	{ Name = "Shrine", Rarity = "Calamity Grade", User = "Sukuna", Description = "Dismantle, Cleave and Fire Arrow" },
	{ Name = "Blood Manipulation", Rarity = "Calamity Grade", User = "Yuji", Description = "Piercing Blood, Supernova and Flowing Red Scale" },
}

function CTConfig.GetRarity(rarityName)
	for _, rarity in CTConfig.Rarities do
		if rarity.Name == rarityName then
			return rarity
		end
	end
	return nil
end

function CTConfig.GetTechnique(techniqueName)
	for _, technique in CTConfig.Techniques do
		if technique.Name == techniqueName then
			return technique
		end
	end
	return nil
end

return CTConfig
