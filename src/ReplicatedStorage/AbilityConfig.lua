-- AbilityConfig (ModuleScript, ReplicatedStorage)
-- Every cursed technique's moves. Keys: Z, X, C = moves, V = ultimate / domain expansion.
--
-- ANIMATIONS: put your animation ID in each move's Animation = "" (e.g. "rbxassetid://123" or just "123").
-- Leave it "" and the move still works, just without an animation.
--
-- Move types:
--   Melee       hits everything in a box in front of you          (Range, Width)
--   Projectile  shoots something forward                          (Speed, Range, Radius, Explosion, Pierce, Count, Spread)
--   AoE         hits everything in a circle                       (Radius, Offset = how far in front the circle is)
--   Dash        rushes forward then hits around you               (Distance, Radius)
--   Buff        powers you up for a while                         (Duration, DamageMult, SpeedMult, DamageTaken)
--   Swap        swaps places with the closest enemy in front      (Range)
--   Domain      domain expansion: a dome that hits everyone inside every tick, can't be blocked
--               (Radius, Duration, TickDamage, TickRate, DamageMult = your damage boost inside)
--
-- Common fields: Damage, CE (cursed energy cost), Cooldown (seconds), Windup (delay before it hits,
-- match it to your animation), Stun (seconds), Knockback (speed; negative pulls enemies in),
-- Color (effect color), Tags (used by clan bonuses: "Gun", "Ranged", "Summon").

local AbilityConfig = {}

AbilityConfig.Keys = { Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V }
AbilityConfig.KeyNames = { "Z", "X", "C", "V" }

-- Animation for every domain expansion that has no animation of its own (one shared hand sign)
AbilityConfig.SharedDomainAnimation = ""

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

AbilityConfig.Techniques = {
	---------------------------------------------------------------------
	-- GRADE 4
	---------------------------------------------------------------------
	["Heavenly Restriction"] = {
		{ Name = "Spear Thrust", Type = "Melee", Damage = 16, CE = 0, Cooldown = 4, Windup = 0.2, Range = 9, Width = 4, Stun = 0.7, Knockback = 25, Color = rgb(220, 220, 220), Animation = "" },
		{ Name = "Spinning Sweep", Type = "AoE", Damage = 14, CE = 0, Cooldown = 6, Windup = 0.25, Radius = 9, Offset = 0, Stun = 0.8, Knockback = 30, Color = rgb(200, 200, 200), Animation = "" },
		{ Name = "Leap Slam", Type = "Dash", Damage = 22, CE = 0, Cooldown = 9, Windup = 0.1, Distance = 30, Radius = 9, Stun = 1.1, Knockback = 40, Color = rgb(240, 240, 240), Animation = "" },
	},

	---------------------------------------------------------------------
	-- GRADE 3
	---------------------------------------------------------------------
	["Construction"] = {
		{ Name = "Revolver Shot", Type = "Projectile", Damage = 14, CE = 10, Cooldown = 3, Windup = 0.15, Speed = 220, Range = 140, Radius = 0.6, Stun = 0.4, Color = rgb(255, 230, 120), Tags = { "Gun", "Ranged" }, Animation = "" },
		{ Name = "Triple Shot", Type = "Projectile", Damage = 8, CE = 18, Cooldown = 6, Windup = 0.15, Speed = 220, Range = 120, Radius = 0.6, Count = 3, Spread = 10, Stun = 0.3, Color = rgb(255, 230, 120), Tags = { "Gun", "Ranged" }, Animation = "" },
		{ Name = "Construct Bullet", Type = "Projectile", Damage = 30, CE = 35, Cooldown = 12, Windup = 0.6, Speed = 260, Range = 180, Radius = 1, Pierce = true, Stun = 1, Knockback = 45, Color = rgb(255, 255, 255), Tags = { "Gun", "Ranged" }, Animation = "" },
	},

	---------------------------------------------------------------------
	-- GRADE 2
	---------------------------------------------------------------------
	["Panda Cores"] = {
		{ Name = "Panda Punch", Type = "Melee", Damage = 18, CE = 10, Cooldown = 4, Windup = 0.2, Range = 7, Width = 5, Stun = 0.8, Knockback = 35, Color = rgb(255, 255, 255), Animation = "" },
		{ Name = "Drumming Beat", Type = "Melee", Damage = 26, CE = 25, Cooldown = 9, Windup = 0.35, Range = 7, Width = 6, Stun = 1.2, Knockback = 15, Color = rgb(120, 120, 120), Animation = "" },
		{ Name = "Core Switch", Type = "Buff", Damage = 0, CE = 30, Cooldown = 25, Windup = 0.3, Duration = 12, DamageMult = 1.25, SpeedMult = 0.9, DamageTaken = 0.75, Color = rgb(90, 90, 90), Animation = "" },
	},

	---------------------------------------------------------------------
	-- GRADE 1
	---------------------------------------------------------------------
	["Ten Shadows"] = {
		{ Name = "Divine Dogs", Type = "Dash", Damage = 18, CE = 15, Cooldown = 5, Windup = 0.25, Distance = 24, Radius = 7, Stun = 0.7, Knockback = 20, Color = rgb(30, 30, 40), Tags = { "Summon" }, Animation = "" },
		{ Name = "Nue", Type = "Projectile", Damage = 22, CE = 25, Cooldown = 8, Windup = 0.3, Speed = 120, Range = 110, Radius = 2.5, Explosion = 8, Stun = 0.9, Knockback = 25, Color = rgb(120, 170, 255), Tags = { "Summon", "Ranged" }, Animation = "" },
		{ Name = "Max Elephant", Type = "AoE", Damage = 30, CE = 40, Cooldown = 14, Windup = 0.6, Radius = 12, Offset = 12, Stun = 1.3, Knockback = 35, Color = rgb(60, 140, 255), Tags = { "Summon" }, Animation = "" },
	},
	["Straw Doll"] = {
		{ Name = "Hairpin", Type = "Projectile", Damage = 9, CE = 12, Cooldown = 4, Windup = 0.2, Speed = 150, Range = 100, Radius = 0.7, Count = 3, Spread = 8, Explosion = 4, Stun = 0.4, Color = rgb(255, 120, 60), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Resonance", Type = "AoE", Damage = 26, CE = 30, Cooldown = 11, Windup = 0.5, Radius = 10, Offset = 14, Stun = 1.2, Knockback = 10, Color = rgb(255, 60, 60), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Hammer Swing", Type = "Melee", Damage = 20, CE = 10, Cooldown = 5, Windup = 0.25, Range = 7, Width = 5, Stun = 0.9, Knockback = 40, Color = rgb(200, 200, 200), Animation = "" },
	},
	["Boogie Woogie"] = {
		{ Name = "Clap", Type = "Swap", Damage = 6, CE = 10, Cooldown = 3, Windup = 0.15, Range = 60, Stun = 0.6, Color = rgb(255, 255, 255), Animation = "" },
		{ Name = "Brutal Combo", Type = "Melee", Damage = 26, CE = 20, Cooldown = 8, Windup = 0.3, Range = 7, Width = 5, Stun = 1.1, Knockback = 45, Color = rgb(255, 200, 120), Animation = "" },
		{ Name = "Fake Clap", Type = "Buff", Damage = 0, CE = 15, Cooldown = 15, Windup = 0.15, Duration = 5, DamageMult = 1.2, SpeedMult = 1.3, DamageTaken = 1, Color = rgb(255, 255, 255), Animation = "" },
	},
	["Black Bird Manipulation"] = {
		{ Name = "Crow Send", Type = "Projectile", Damage = 14, CE = 12, Cooldown = 4, Windup = 0.2, Speed = 110, Range = 110, Radius = 1.5, Stun = 0.5, Color = rgb(20, 20, 30), Tags = { "Summon", "Ranged" }, Animation = "" },
		{ Name = "Axe Swing", Type = "Melee", Damage = 22, CE = 12, Cooldown = 5, Windup = 0.3, Range = 8, Width = 7, Stun = 0.9, Knockback = 35, Color = rgb(180, 180, 200), Animation = "" },
		{ Name = "Bird Strike", Type = "Projectile", Damage = 38, CE = 45, Cooldown = 15, Windup = 0.5, Speed = 200, Range = 150, Radius = 2, Explosion = 9, Stun = 1.2, Knockback = 50, Color = rgb(40, 20, 60), Tags = { "Summon", "Ranged" }, Animation = "" },
	},
	["Ratio"] = {
		{ Name = "7:3 Slash", Type = "Melee", Damage = 24, CE = 15, Cooldown = 5, Windup = 0.25, Range = 8, Width = 4, Stun = 0.9, Knockback = 20, Color = rgb(255, 220, 100), Animation = "" },
		{ Name = "Collapse", Type = "AoE", Damage = 26, CE = 30, Cooldown = 10, Windup = 0.45, Radius = 11, Offset = 6, Stun = 1.2, Knockback = 30, Color = rgb(150, 120, 90), Animation = "" },
		{ Name = "Overtime", Type = "Buff", Damage = 0, CE = 35, Cooldown = 30, Windup = 0.4, Duration = 15, DamageMult = 1.35, SpeedMult = 1.1, DamageTaken = 0.9, Color = rgb(255, 200, 60), Animation = "" },
	},
	["Cursed Speech"] = {
		{ Name = "Stop", Type = "AoE", Damage = 4, CE = 20, Cooldown = 9, Windup = 0.2, Radius = 14, Offset = 8, Stun = 2, Knockback = 0, Color = rgb(150, 220, 255), Animation = "" },
		{ Name = "Blast Away", Type = "AoE", Damage = 20, CE = 25, Cooldown = 8, Windup = 0.25, Radius = 12, Offset = 9, Stun = 0.9, Knockback = 70, Color = rgb(120, 200, 255), Animation = "" },
		{ Name = "Crush", Type = "AoE", Damage = 30, CE = 35, Cooldown = 12, Windup = 0.3, Radius = 10, Offset = 9, Stun = 1.4, Knockback = 0, Color = rgb(60, 120, 255), Animation = "" },
	},

	---------------------------------------------------------------------
	-- SPECIAL GRADE
	---------------------------------------------------------------------
	["Cursed Spirit Manipulation"] = {
		{ Name = "Summon Curse", Type = "Dash", Damage = 22, CE = 18, Cooldown = 5, Windup = 0.25, Distance = 26, Radius = 8, Stun = 0.8, Knockback = 25, Color = rgb(90, 50, 120), Tags = { "Summon" }, Animation = "" },
		{ Name = "Curse Swarm", Type = "Projectile", Damage = 12, CE = 25, Cooldown = 8, Windup = 0.3, Speed = 110, Range = 110, Radius = 1.8, Count = 5, Spread = 14, Stun = 0.5, Color = rgb(110, 60, 150), Tags = { "Summon", "Ranged" }, Animation = "" },
		{ Name = "Curse Wall", Type = "AoE", Damage = 24, CE = 30, Cooldown = 12, Windup = 0.35, Radius = 10, Offset = 0, Stun = 1, Knockback = 55, Color = rgb(70, 40, 100), Tags = { "Summon" }, Animation = "" },
		{ Name = "Maximum: Uzumaki", Type = "Projectile", Ultimate = true, Damage = 85, CE = 80, Cooldown = 60, Windup = 1, Speed = 140, Range = 160, Radius = 4, Explosion = 18, Pierce = true, Stun = 2, Knockback = 70, Color = rgb(40, 20, 60), Tags = { "Summon", "Ranged" }, Animation = "" },
	},
	["Copy"] = {
		{ Name = "Katana Slash", Type = "Melee", Damage = 22, CE = 12, Cooldown = 4, Windup = 0.2, Range = 9, Width = 6, Stun = 0.8, Knockback = 25, Color = rgb(200, 220, 255), Animation = "" },
		{ Name = "Rika Summon", Type = "AoE", Damage = 32, CE = 35, Cooldown = 12, Windup = 0.5, Radius = 11, Offset = 9, Stun = 1.2, Knockback = 45, Color = rgb(255, 255, 255), Tags = { "Summon" }, Animation = "" },
		{ Name = "Copied Cursed Speech", Type = "AoE", Damage = 18, CE = 30, Cooldown = 10, Windup = 0.25, Radius = 14, Offset = 8, Stun = 1.8, Knockback = 40, Color = rgb(150, 220, 255), Animation = "" },
		{ Name = "Authentic Mutual Love", Type = "Domain", Ultimate = true, Damage = 0, CE = 90, Cooldown = 75, Windup = 1, Radius = 40, Duration = 8, TickDamage = 9, TickRate = 0.5, DamageMult = 1.3, Color = rgb(220, 220, 255), Animation = "" },
	},
	["Star Rage"] = {
		{ Name = "Heavy Punch", Type = "Melee", Damage = 26, CE = 15, Cooldown = 5, Windup = 0.3, Range = 7, Width = 5, Stun = 1, Knockback = 60, Color = rgb(255, 230, 160), Animation = "" },
		{ Name = "Garuda Strike", Type = "Projectile", Damage = 28, CE = 25, Cooldown = 9, Windup = 0.35, Speed = 170, Range = 120, Radius = 2.5, Explosion = 9, Stun = 1, Knockback = 50, Color = rgb(255, 200, 80), Tags = { "Summon", "Ranged" }, Animation = "" },
		{ Name = "Jump Slam", Type = "Dash", Damage = 32, CE = 30, Cooldown = 11, Windup = 0.15, Distance = 34, Radius = 11, Stun = 1.3, Knockback = 55, Color = rgb(255, 240, 200), Animation = "" },
		{ Name = "Virtual Mass Black Hole", Type = "AoE", Ultimate = true, Damage = 95, CE = 85, Cooldown = 70, Windup = 1.2, Radius = 24, Offset = 20, Stun = 2.5, Knockback = -45, Color = rgb(20, 10, 30), Animation = "" },
	},
	["Idle Death Gamble"] = {
		{ Name = "Rapid Punches", Type = "Melee", Damage = 20, CE = 12, Cooldown = 4, Windup = 0.15, Range = 7, Width = 5, Stun = 0.9, Knockback = 15, Color = rgb(120, 255, 160), Animation = "" },
		{ Name = "Shutter Doors", Type = "AoE", Damage = 24, CE = 25, Cooldown = 10, Windup = 0.35, Radius = 9, Offset = 10, Stun = 1.5, Knockback = 0, Color = rgb(200, 200, 200), Animation = "" },
		{ Name = "Pachinko Ball", Type = "Projectile", Damage = 20, CE = 20, Cooldown = 7, Windup = 0.25, Speed = 180, Range = 120, Radius = 1.5, Explosion = 6, Stun = 0.8, Knockback = 30, Color = rgb(230, 230, 230), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Domain: Idle Death Gamble", Type = "Domain", Ultimate = true, Damage = 0, CE = 90, Cooldown = 75, Windup = 1, Radius = 38, Duration = 10, TickDamage = 6, TickRate = 0.5, DamageMult = 1.5, Color = rgb(120, 255, 160), Animation = "" },
	},

	---------------------------------------------------------------------
	-- DISASTER GRADE
	---------------------------------------------------------------------
	["Disaster Flames"] = {
		{ Name = "Ember Insects", Type = "Projectile", Damage = 10, CE = 15, Cooldown = 4, Windup = 0.2, Speed = 120, Range = 110, Radius = 1.2, Count = 4, Spread = 12, Explosion = 5, Stun = 0.4, Color = rgb(255, 120, 30), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Eruption", Type = "AoE", Damage = 30, CE = 30, Cooldown = 10, Windup = 0.45, Radius = 10, Offset = 14, Stun = 1.2, Knockback = 50, Color = rgb(255, 80, 20), Animation = "" },
		{ Name = "Maximum: Meteor", Type = "AoE", Damage = 45, CE = 55, Cooldown = 18, Windup = 1, Radius = 16, Offset = 22, Stun = 1.8, Knockback = 60, Color = rgb(255, 60, 0), Animation = "" },
		{ Name = "Coffin of the Iron Mountain", Type = "Domain", Ultimate = true, Damage = 0, CE = 95, Cooldown = 80, Windup = 1, Radius = 40, Duration = 8, TickDamage = 11, TickRate = 0.5, DamageMult = 1.3, Color = rgb(255, 90, 20), Animation = "" },
	},
	["Disaster Plants"] = {
		{ Name = "Root Spikes", Type = "AoE", Damage = 22, CE = 15, Cooldown = 5, Windup = 0.3, Radius = 8, Offset = 12, Stun = 1, Knockback = 25, Color = rgb(120, 80, 40), Animation = "" },
		{ Name = "Cursed Buds", Type = "Projectile", Damage = 14, CE = 20, Cooldown = 7, Windup = 0.25, Speed = 100, Range = 100, Radius = 1.3, Count = 3, Spread = 15, Explosion = 6, Stun = 0.7, Color = rgb(255, 150, 200), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Flower Field", Type = "Buff", Damage = 0, CE = 30, Cooldown = 25, Windup = 0.4, Duration = 12, DamageMult = 1.1, SpeedMult = 1, DamageTaken = 0.6, Color = rgb(120, 220, 120), Animation = "" },
		{ Name = "Domain Expansion", Type = "Domain", Ultimate = true, Damage = 0, CE = 95, Cooldown = 80, Windup = 1, Radius = 40, Duration = 9, TickDamage = 9, TickRate = 0.5, DamageMult = 1.25, Color = rgb(90, 200, 90), Animation = "" },
	},
	["Disaster Tides"] = {
		{ Name = "Water Wave", Type = "Projectile", Damage = 20, CE = 15, Cooldown = 5, Windup = 0.3, Speed = 90, Range = 90, Radius = 4, Pierce = true, Stun = 0.8, Knockback = 40, Color = rgb(40, 150, 255), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Fish Swarm", Type = "Projectile", Damage = 9, CE = 25, Cooldown = 8, Windup = 0.3, Speed = 130, Range = 110, Radius = 1.2, Count = 6, Spread = 18, Stun = 0.4, Color = rgb(80, 200, 255), Tags = { "Summon", "Ranged" }, Animation = "" },
		{ Name = "Tsunami", Type = "AoE", Damage = 38, CE = 50, Cooldown = 16, Windup = 0.8, Radius = 15, Offset = 14, Stun = 1.5, Knockback = 65, Color = rgb(20, 100, 220), Animation = "" },
		{ Name = "Horizon of the Captivating Skandha", Type = "Domain", Ultimate = true, Damage = 0, CE = 95, Cooldown = 80, Windup = 1, Radius = 42, Duration = 9, TickDamage = 10, TickRate = 0.5, DamageMult = 1.25, Color = rgb(40, 170, 255), Animation = "" },
	},
	["Idle Transfiguration"] = {
		{ Name = "Soul Touch", Type = "Melee", Damage = 26, CE = 18, Cooldown = 5, Windup = 0.2, Range = 6, Width = 4, Stun = 1.1, Knockback = 10, Color = rgb(140, 200, 220), Animation = "" },
		{ Name = "Transfigured Humans", Type = "Projectile", Damage = 16, CE = 25, Cooldown = 9, Windup = 0.35, Speed = 70, Range = 80, Radius = 2.5, Count = 3, Spread = 20, Explosion = 6, Stun = 0.7, Color = rgb(150, 120, 150), Tags = { "Summon", "Ranged" }, Animation = "" },
		{ Name = "Blade Arm", Type = "Dash", Damage = 28, CE = 25, Cooldown = 8, Windup = 0.15, Distance = 28, Radius = 7, Stun = 1, Knockback = 35, Color = rgb(170, 220, 240), Animation = "" },
		{ Name = "Self-Embodiment of Perfection", Type = "Domain", Ultimate = true, Damage = 0, CE = 95, Cooldown = 80, Windup = 1, Radius = 36, Duration = 8, TickDamage = 12, TickRate = 0.5, DamageMult = 1.3, Color = rgb(120, 180, 210), Animation = "" },
	},

	---------------------------------------------------------------------
	-- CALAMITY GRADE
	---------------------------------------------------------------------
	["Limitless"] = {
		{ Name = "Blue", Type = "AoE", Damage = 20, CE = 20, Cooldown = 6, Windup = 0.35, Radius = 12, Offset = 16, Stun = 1.2, Knockback = -50, Color = rgb(60, 120, 255), Animation = "" },
		{ Name = "Red", Type = "Projectile", Damage = 34, CE = 30, Cooldown = 9, Windup = 0.45, Speed = 200, Range = 140, Radius = 2.5, Explosion = 10, Stun = 1.2, Knockback = 80, Color = rgb(255, 40, 40), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Hollow Purple", Type = "Projectile", Damage = 70, CE = 60, Cooldown = 22, Windup = 1.1, Speed = 150, Range = 200, Radius = 6, Pierce = true, Stun = 1.8, Knockback = 60, Color = rgb(170, 60, 255), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Infinite Void", Type = "Domain", Ultimate = true, Damage = 0, CE = 100, Cooldown = 90, Windup = 1, Radius = 45, Duration = 8, TickDamage = 12, TickRate = 0.5, DamageMult = 1.35, Color = rgb(30, 20, 60), Animation = "" },
	},
	["Shrine"] = {
		{ Name = "Dismantle", Type = "Projectile", Damage = 18, CE = 15, Cooldown = 3.5, Windup = 0.15, Speed = 240, Range = 120, Radius = 3, Pierce = true, Stun = 0.6, Color = rgb(255, 255, 255), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Cleave", Type = "Melee", Damage = 34, CE = 25, Cooldown = 8, Windup = 0.3, Range = 8, Width = 5, Stun = 1.2, Knockback = 30, Color = rgb(200, 30, 30), Animation = "" },
		{ Name = "Fire Arrow", Type = "Projectile", Damage = 55, CE = 55, Cooldown = 20, Windup = 1, Speed = 170, Range = 180, Radius = 2.5, Explosion = 16, Stun = 1.6, Knockback = 70, Color = rgb(255, 100, 20), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Malevolent Shrine", Type = "Domain", Ultimate = true, Damage = 0, CE = 100, Cooldown = 90, Windup = 1, Radius = 50, Duration = 8, TickDamage = 13, TickRate = 0.4, DamageMult = 1.35, Color = rgb(150, 0, 20), Animation = "" },
	},
	["Blood Manipulation"] = {
		{ Name = "Piercing Blood", Type = "Projectile", Damage = 26, CE = 20, Cooldown = 6, Windup = 0.4, Speed = 280, Range = 160, Radius = 1, Pierce = true, Stun = 0.8, Knockback = 20, Color = rgb(200, 0, 20), Tags = { "Ranged" }, Animation = "" },
		{ Name = "Supernova", Type = "AoE", Damage = 30, CE = 30, Cooldown = 10, Windup = 0.35, Radius = 12, Offset = 0, Stun = 1.1, Knockback = 55, Color = rgb(255, 30, 40), Animation = "" },
		{ Name = "Flowing Red Scale", Type = "Buff", Damage = 0, CE = 35, Cooldown = 25, Windup = 0.3, Duration = 12, DamageMult = 1.3, SpeedMult = 1.25, DamageTaken = 0.85, Color = rgb(220, 20, 40), Animation = "" },
		{ Name = "Black Flash", Type = "Dash", Ultimate = true, Damage = 110, CE = 70, Cooldown = 55, Windup = 0.6, Distance = 26, Radius = 8, Stun = 2.2, Knockback = 90, Color = rgb(20, 0, 0), Animation = "" },
	},
}

function AbilityConfig.GetMoves(techniqueName)
	return techniqueName and AbilityConfig.Techniques[techniqueName] or nil
end

return AbilityConfig
