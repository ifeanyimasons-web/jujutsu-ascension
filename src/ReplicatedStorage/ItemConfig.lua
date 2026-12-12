-- ItemConfig (ModuleScript, ReplicatedStorage)
-- Every item: consumables you use, and cursed tools you equip (one at a time).
--
-- Fields:
--   Type         "Consumable" or "Tool"
--   Rarity       just for the color in menus (uses the same grade names as clans)
--   Description  shown in the inventory and shop
--   Price        Yen in the shop. Leave it out (nil) and the item isn't sold (drop / reward only)
--   Tradeable    false = can't be traded (default: tradeable)
--   Effect       what a consumable does:
--                  { Heal = 0.4 }                 heals 40% of max health
--                  { RestoreCE = 1 }              refills 100% cursed energy
--                  { Boost = "XP", Minutes = 15 } 2x XP for 15 minutes (also "Yen")
--                  { ClanSpins = 1 } / { CTSpins = 1 }
--   UseCooldown  seconds before you can use another item of this kind
--   Bonuses      what a cursed tool gives while equipped (same names as CombatConfig.ClanBonuses)
--
-- Tool models: put a Model named exactly like the tool inside a Folder called "ToolModels"
-- in ReplicatedStorage, with a Part named "Handle". It gets attached to your right arm.

local ItemConfig = {}

ItemConfig.RarityColors = {
	["Grade 4"] = Color3.fromRGB(170, 170, 170),
	["Grade 3"] = Color3.fromRGB(90, 210, 110),
	["Grade 2"] = Color3.fromRGB(80, 160, 255),
	["Grade 1"] = Color3.fromRGB(170, 90, 255),
	["Special Grade"] = Color3.fromRGB(255, 200, 60),
	["Disaster Grade"] = Color3.fromRGB(255, 110, 30),
	["Calamity Grade"] = Color3.fromRGB(255, 50, 70),
}

ItemConfig.Items = {
	---------------------------------------------------------------------
	-- CONSUMABLES
	---------------------------------------------------------------------
	["Healing Talisman"] = {
		Type = "Consumable",
		Rarity = "Grade 4",
		Description = "Heals 40% of your health.",
		Price = 150,
		Effect = { Heal = 0.4 },
		UseCooldown = 10,
	},
	["Reverse Cursed Talisman"] = {
		Type = "Consumable",
		Rarity = "Grade 1",
		Description = "Heals you to full health.",
		Price = 900,
		Effect = { Heal = 1 },
		UseCooldown = 30,
	},
	["Cursed Energy Vial"] = {
		Type = "Consumable",
		Rarity = "Grade 3",
		Description = "Refills all of your cursed energy.",
		Price = 250,
		Effect = { RestoreCE = 1 },
		UseCooldown = 15,
	},
	["XP Scroll"] = {
		Type = "Consumable",
		Rarity = "Grade 2",
		Description = "2x XP for 15 minutes.",
		Price = 1500,
		Effect = { Boost = "XP", Minutes = 15 },
		UseCooldown = 1,
	},
	["Fortune Charm"] = {
		Type = "Consumable",
		Rarity = "Grade 2",
		Description = "2x Yen for 15 minutes.",
		Price = 1500,
		Effect = { Boost = "Yen", Minutes = 15 },
		UseCooldown = 1,
	},
	["Clan Spin Token"] = {
		Type = "Consumable",
		Rarity = "Special Grade",
		Description = "Use for +1 Clan Spin.",
		Effect = { ClanSpins = 1 },
		UseCooldown = 1,
	},
	["CT Spin Token"] = {
		Type = "Consumable",
		Rarity = "Special Grade",
		Description = "Use for +1 Cursed Technique Spin.",
		Effect = { CTSpins = 1 },
		UseCooldown = 1,
	},

	---------------------------------------------------------------------
	-- CURSED TOOLS (equip one)
	---------------------------------------------------------------------
	["Slaughter Demon"] = {
		Type = "Tool",
		Rarity = "Grade 3",
		Description = "A cursed knife. +10% M1 damage.",
		Price = 2000,
		Bonuses = { M1Damage = 1.1 },
	},
	["Dragon-Bone"] = {
		Type = "Tool",
		Rarity = "Grade 1",
		Description = "A heavy cursed blade. +18% M1 damage.",
		Price = 7500,
		Bonuses = { M1Damage = 1.18 },
	},
	["Playful Cloud"] = {
		Type = "Tool",
		Rarity = "Special Grade",
		Description = "A three-section staff. +28% M1 damage.",
		Price = 20000,
		Bonuses = { M1Damage = 1.28 },
	},
	["Inverted Spear of Heaven"] = {
		Type = "Tool",
		Rarity = "Special Grade",
		Description = "+18% M1 damage, +8% speed. Dropped by bosses.",
		Bonuses = { M1Damage = 1.18, WalkSpeed = 1.08 },
	},
	["Split Soul Katana"] = {
		Type = "Tool",
		Rarity = "Disaster Grade",
		Description = "+22% M1 damage, +8% technique damage. Dropped by raid bosses.",
		Bonuses = { M1Damage = 1.22, AbilityDamage = 1.08 },
	},
}

-- Order items appear in the shop
ItemConfig.ShopOrder = {
	"Healing Talisman",
	"Cursed Energy Vial",
	"Reverse Cursed Talisman",
	"XP Scroll",
	"Fortune Charm",
	"Slaughter Demon",
	"Dragon-Bone",
	"Playful Cloud",
}

-- Selling gives back this much of the shop price (items without a price sell for SellPriceDefault)
ItemConfig.SellRate = 0.3
ItemConfig.SellPriceDefault = 100

function ItemConfig.GetItem(name)
	return name and ItemConfig.Items[name] or nil
end

function ItemConfig.SellPrice(name)
	local item = ItemConfig.Items[name]
	if not item then
		return 0
	end
	return item.Price and math.floor(item.Price * ItemConfig.SellRate) or ItemConfig.SellPriceDefault
end

return ItemConfig
