-- QuestConfig (ModuleScript, ReplicatedStorage)
-- NPCs and their quests.
--
-- NPC POSITIONS: make a Folder in Workspace called "NPCSpots" and put a Part in it for each NPC,
-- named exactly like the NPC (e.g. "Gojo"). The NPC stands on that part, facing
-- the way the part faces. NPCs without a part use their Position below.
--
-- NPC LOOKS: Color = clothes, SkinColor = skin, Hair = hair color, Blindfold = blindfold color.
-- Want a proper model instead? Put a rig (Model with a Humanoid) named exactly like the NPC in a
-- Folder called "NPCModels" in ReplicatedStorage and it will be used instead.
--
-- Quest types:
--   KillCurse   exorcise curses. Target = "Grade4", "Grade3", "Grade2", "Grade1", "SpecialGrade",
--               "Raid" (raid boss) or "Any"
--   PvPKill     defeat other players
--   ReachLevel  reach a level (Amount = the level)
--   UseItem     use consumables (Target = item name or "Any")
--
-- Repeatable quests can be taken again after Cooldown seconds. One-time quests can only be done once.

local QuestConfig = {}

QuestConfig.MaxActiveQuests = 3

QuestConfig.NPCs = {
	{
		Name = "Gojo",
		Title = "Sorcerer Instructor",
		Role = "Quests",
		Position = Vector3.new(20, 3, 30),
		Color = Color3.fromRGB(20, 20, 28), -- black uniform
		SkinColor = Color3.fromRGB(234, 204, 180),
		Hair = Color3.fromRGB(245, 245, 250), -- white spiky hair
		Blindfold = Color3.fromRGB(15, 15, 18),
		Quests = { "FirstSteps", "Grade4Hunt", "Grade3Hunt", "ReachGrade3", "Grade2Hunt", "ReachGrade2" },
	},
	{
		Name = "Window Agent",
		Role = "Quests",
		Position = Vector3.new(-20, 3, 30),
		Color = Color3.fromRGB(30, 30, 30),
		Quests = { "Grade1Hunt", "SpecialHunt", "RaidHunt", "Duelist", "ReachGrade1", "ReachSpecial" },
	},
	{
		Name = "Tool Merchant",
		Role = "Shop",
		Position = Vector3.new(0, 3, 38),
		Color = Color3.fromRGB(90, 60, 40),
	},
}

QuestConfig.Quests = {
	FirstSteps = {
		Name = "First Steps",
		Description = "Exorcise 3 curses of any grade.",
		Type = "KillCurse",
		Target = "Any",
		Amount = 3,
		MinLevel = 1,
		Repeatable = false,
		Rewards = { XP = 100, Yen = 300, Items = { ["Healing Talisman"] = 3 } },
	},
	Grade4Hunt = {
		Name = "Pest Control",
		Description = "Exorcise 8 Grade 4 curses.",
		Type = "KillCurse",
		Target = "Grade4",
		Amount = 8,
		MinLevel = 1,
		Repeatable = true,
		Cooldown = 600,
		Rewards = { XP = 180, Yen = 150 },
	},
	Grade3Hunt = {
		Name = "Rising Threat",
		Description = "Exorcise 6 Grade 3 curses.",
		Type = "KillCurse",
		Target = "Grade3",
		Amount = 6,
		MinLevel = 8,
		Repeatable = true,
		Cooldown = 600,
		Rewards = { XP = 420, Yen = 300, Items = { ["Cursed Energy Vial"] = 1 } },
	},
	Grade2Hunt = {
		Name = "Dangerous Ground",
		Description = "Exorcise 5 Grade 2 curses.",
		Type = "KillCurse",
		Target = "Grade2",
		Amount = 5,
		MinLevel = 20,
		Repeatable = true,
		Cooldown = 900,
		Rewards = { XP = 900, Yen = 600 },
	},
	Grade1Hunt = {
		Name = "Grade 1 Mission",
		Description = "Exorcise 4 Grade 1 curses.",
		Type = "KillCurse",
		Target = "Grade1",
		Amount = 4,
		MinLevel = 40,
		Repeatable = true,
		Cooldown = 1200,
		Rewards = { XP = 2000, Yen = 1200, Items = { ["Reverse Cursed Talisman"] = 1 } },
	},
	SpecialHunt = {
		Name = "Special Grade Threat",
		Description = "Help exorcise a Special Grade curse.",
		Type = "KillCurse",
		Target = "SpecialGrade",
		Amount = 1,
		MinLevel = 55,
		Repeatable = true,
		Cooldown = 1800,
		Rewards = { XP = 3000, Yen = 2500, Items = { ["CT Spin Token"] = 1 } },
	},
	RaidHunt = {
		Name = "Raid Survivor",
		Description = "Help defeat a raid boss.",
		Type = "KillCurse",
		Target = "Raid",
		Amount = 1,
		MinLevel = 1,
		Repeatable = true,
		Cooldown = 3600,
		Rewards = { XP = 1500, Yen = 2000, Items = { ["Clan Spin Token"] = 1 } },
	},
	Duelist = {
		Name = "Duelist",
		Description = "Defeat 5 players.",
		Type = "PvPKill",
		Amount = 5,
		MinLevel = 10,
		Repeatable = true,
		Cooldown = 1800,
		Rewards = { XP = 800, Yen = 700 },
	},
	ReachGrade3 = {
		Name = "Promotion: Grade 3",
		Description = "Reach level 10.",
		Type = "ReachLevel",
		Amount = 10,
		MinLevel = 1,
		Repeatable = false,
		Rewards = { Yen = 1000, ClanSpins = 1, CTSpins = 1 },
	},
	ReachGrade2 = {
		Name = "Promotion: Grade 2",
		Description = "Reach level 25.",
		Type = "ReachLevel",
		Amount = 25,
		MinLevel = 1,
		Repeatable = false,
		Rewards = { Yen = 2500, ClanSpins = 2, CTSpins = 2 },
	},
	ReachGrade1 = {
		Name = "Promotion: Grade 1",
		Description = "Reach level 45.",
		Type = "ReachLevel",
		Amount = 45,
		MinLevel = 1,
		Repeatable = false,
		Rewards = { Yen = 6000, ClanSpins = 3, CTSpins = 3 },
	},
	ReachSpecial = {
		Name = "Promotion: Special Grade",
		Description = "Reach level 70.",
		Type = "ReachLevel",
		Amount = 70,
		MinLevel = 1,
		Repeatable = false,
		Rewards = { Yen = 15000, ClanSpins = 5, CTSpins = 5, Items = { ["Inverted Spear of Heaven"] = 1 } },
	},
}

return QuestConfig
