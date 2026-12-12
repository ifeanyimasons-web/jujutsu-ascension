-- EnemyConfig (ModuleScript, ReplicatedStorage)
-- Cursed spirits that roam the map.

local EnemyConfig = {}

-- Animation IDs for curses (optional, leave "" for none). Made on an R6 rig.
EnemyConfig.Animations = {
	Walk = "",
	Attack = "",
}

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
		IsBoss = true,
	},
}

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
