-- EnemyConfig (ModuleScript, ReplicatedStorage)
-- Cursed spirits that roam the map.

local EnemyConfig = {}

-- Animation IDs for curses (optional, leave "" for none). Made on an R6 rig.
EnemyConfig.Animations = {
	Walk = "",
	Attack = "",
}

-- Drops = { { Item = "name from ItemConfig", Chance = 0.1 } }  (0.1 = 10% chance)
-- Every player who helped gets their own roll.

--[[
	Where curses spawn:
	Make a Folder in Workspace called "CurseSpawns" and put invisible Parts in it.
	Give each Part an attribute named "Curse" (type: string) set to one of the names below,
	e.g. "Grade4". If there is no CurseSpawns folder, a default ring of spawns is made for testing.
]]
EnemyConfig.Curses = {
	Grade4 = {
		DisplayName = "Grade 4 Curse",
		Level = 1,
		MaxHealth = 60,
		Damage = 6,
		WalkSpeed = 12,
		AttackRange = 5,
		AttackCooldown = 1.4,
		AggroRange = 35,
		XP = 25,
		Yen = { 5, 10 },
		Scale = 1,
		Color = Color3.fromRGB(70, 60, 80),
		Glow = Color3.fromRGB(170, 170, 170),
		RespawnTime = 15,
		Drops = { { Item = "Healing Talisman", Chance = 0.08 } },
	},
	Grade3 = {
		DisplayName = "Grade 3 Curse",
		Level = 10,
		MaxHealth = 160,
		Damage = 11,
		WalkSpeed = 13,
		AttackRange = 5,
		AttackCooldown = 1.3,
		AggroRange = 40,
		XP = 60,
		Yen = { 12, 22 },
		Scale = 1.15,
		Color = Color3.fromRGB(50, 70, 55),
		Glow = Color3.fromRGB(90, 210, 110),
		RespawnTime = 20,
		Drops = { { Item = "Healing Talisman", Chance = 0.12 }, { Item = "Cursed Energy Vial", Chance = 0.06 } },
	},
	Grade2 = {
		DisplayName = "Grade 2 Curse",
		Level = 25,
		MaxHealth = 380,
		Damage = 17,
		WalkSpeed = 14,
		AttackRange = 6,
		AttackCooldown = 1.25,
		AggroRange = 45,
		XP = 140,
		Yen = { 30, 50 },
		Scale = 1.3,
		Color = Color3.fromRGB(40, 50, 80),
		Glow = Color3.fromRGB(80, 160, 255),
		RespawnTime = 30,
		Drops = { { Item = "Cursed Energy Vial", Chance = 0.12 }, { Item = "Slaughter Demon", Chance = 0.01 } },
	},
	Grade1 = {
		DisplayName = "Grade 1 Curse",
		Level = 45,
		MaxHealth = 900,
		Damage = 26,
		WalkSpeed = 15,
		AttackRange = 7,
		AttackCooldown = 1.2,
		AggroRange = 50,
		XP = 350,
		Yen = { 70, 110 },
		Scale = 1.6,
		Color = Color3.fromRGB(55, 30, 75),
		Glow = Color3.fromRGB(170, 90, 255),
		RespawnTime = 45,
		Drops = { { Item = "Reverse Cursed Talisman", Chance = 0.08 }, { Item = "XP Scroll", Chance = 0.04 }, { Item = "Dragon-Bone", Chance = 0.01 } },
	},
	SpecialGrade = {
		DisplayName = "Special Grade Curse",
		Level = 70,
		MaxHealth = 4000,
		Damage = 45,
		WalkSpeed = 16,
		AttackRange = 10,
		AttackCooldown = 1.5,
		AggroRange = 60,
		XP = 1800,
		Yen = { 400, 650 },
		Scale = 2.4,
		Color = Color3.fromRGB(60, 15, 20),
		Glow = Color3.fromRGB(255, 200, 60),
		RespawnTime = 180,
		Drops = {
			{ Item = "CT Spin Token", Chance = 0.35 },
			{ Item = "Clan Spin Token", Chance = 0.35 },
			{ Item = "Inverted Spear of Heaven", Chance = 0.05 },
		},
		IsBoss = true,
		SlamCooldown = 9, -- bosses smash the ground around them every few seconds
	},
}

---------------------------------------------------------------------
-- RAID BOSS EVENT
-- Every few minutes a raid boss appears. Everyone who helps gets the rewards.
-- Spawn point: a Part in Workspace named "RaidSpawn" (else Raid.DefaultSpawn).
---------------------------------------------------------------------
EnemyConfig.Raid = {
	Enabled = true,
	EveryMinutes = 20,
	WarningSeconds = 30, -- announcement before it spawns
	DespawnMinutes = 6, -- leaves if nobody beats it in time
	MinShare = 0.02, -- deal 2% of its health to get rewards
	DefaultSpawn = Vector3.new(0, 5, -120),
	Boss = {
		DisplayName = "Raid Boss: Cursed Womb",
		Level = 80,
		MaxHealth = 15000,
		Damage = 55,
		WalkSpeed = 15,
		AttackRange = 12,
		AttackCooldown = 1.6,
		AggroRange = 90,
		XP = 4000,
		Yen = { 1500, 2500 },
		Scale = 3.2,
		Color = Color3.fromRGB(35, 0, 10),
		Glow = Color3.fromRGB(255, 40, 80),
		IsBoss = true,
		SlamCooldown = 6,
		Drops = {
			{ Item = "Clan Spin Token", Chance = 0.6 },
			{ Item = "CT Spin Token", Chance = 0.6 },
			{ Item = "Split Soul Katana", Chance = 0.08 },
			{ Item = "Inverted Spear of Heaven", Chance = 0.06 },
		},
	},
}

-- false = no curses spawn when the server starts (set to true to turn them back on)
EnemyConfig.SpawnCursesAtStart = false

-- Used only when Workspace has no "CurseSpawns" folder
EnemyConfig.DefaultSpawns = {
	{ Curse = "Grade4", Position = Vector3.new(45, 5, 10) },
	{ Curse = "Grade4", Position = Vector3.new(50, 5, -15) },
	{ Curse = "Grade4", Position = Vector3.new(-45, 5, 15) },
	{ Curse = "Grade4", Position = Vector3.new(-50, 5, -10) },
	{ Curse = "Grade3", Position = Vector3.new(90, 5, 40) },
	{ Curse = "Grade3", Position = Vector3.new(-90, 5, 40) },
	{ Curse = "Grade3", Position = Vector3.new(0, 5, 95) },
	{ Curse = "Grade2", Position = Vector3.new(130, 5, -70) },
	{ Curse = "Grade2", Position = Vector3.new(-130, 5, -70) },
	{ Curse = "Grade1", Position = Vector3.new(170, 5, 120) },
	{ Curse = "Grade1", Position = Vector3.new(-170, 5, 120) },
	{ Curse = "SpecialGrade", Position = Vector3.new(0, 5, -200) },
}

return EnemyConfig
