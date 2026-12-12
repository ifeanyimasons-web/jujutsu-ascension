-- ProgressionConfig (ModuleScript, ReplicatedStorage)
-- Levels, sorcerer grade ranks, Yen and spin prices.

local ProgressionConfig = {}

ProgressionConfig.MaxLevel = 100

-- XP needed to go from `level` to `level + 1`
function ProgressionConfig.XPForLevel(level)
	return math.floor(60 * level ^ 1.55)
end

-- Your sorcerer rank goes up as you level
ProgressionConfig.Grades = {
	{ Name = "Grade 4", MinLevel = 1, Color = Color3.fromRGB(170, 170, 170) },
	{ Name = "Grade 3", MinLevel = 10, Color = Color3.fromRGB(90, 210, 110) },
	{ Name = "Grade 2", MinLevel = 25, Color = Color3.fromRGB(80, 160, 255) },
	{ Name = "Grade 1", MinLevel = 45, Color = Color3.fromRGB(170, 90, 255) },
	{ Name = "Special Grade", MinLevel = 70, Color = Color3.fromRGB(255, 200, 60) },
}

function ProgressionConfig.GetGrade(level)
	local result = ProgressionConfig.Grades[1]
	for _, grade in ProgressionConfig.Grades do
		if level >= grade.MinLevel then
			result = grade
		end
	end
	return result
end

-- Stats gained per level
ProgressionConfig.HealthPerLevel = 3 -- max health
ProgressionConfig.DamagePerLevel = 0.012 -- +1.2% damage per level
ProgressionConfig.CEPerLevel = 1.5 -- max cursed energy

-- The V move (ultimate / domain expansion) unlocks at this level.
-- In Roblox Studio it's always unlocked so you can test it.
ProgressionConfig.UltimateUnlockLevel = 45 -- Grade 1
ProgressionConfig.UnlockEverythingInStudio = true

-- Yen and spins
ProgressionConfig.StartingYen = 0
ProgressionConfig.StartingClanSpins = 10
ProgressionConfig.StartingCTSpins = 10
ProgressionConfig.ClanSpinPrice = 500 -- Yen per clan spin
ProgressionConfig.CTSpinPrice = 750 -- Yen per CT spin

-- PvP rewards for defeating another player
ProgressionConfig.PvPKillXP = 40
ProgressionConfig.PvPKillXPPerLevel = 3 -- extra XP per level of the player you beat
ProgressionConfig.PvPKillYen = 25

return ProgressionConfig
