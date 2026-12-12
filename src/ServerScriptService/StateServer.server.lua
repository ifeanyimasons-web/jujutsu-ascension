-- StateServer (Script, ServerScriptService)
-- Sends each player a copy of their inventory, quests, boosts, daily reward and settings
-- (the menus read this), and saves their settings.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local Remotes = require(ServerScriptService:WaitForChild("Remotes"))

local SNAPSHOT_KEYS = {
	Loaded = true,
	Inventory = true,
	EquippedTool = true,
	Quests = true,
	QuestCooldowns = true,
	CompletedQuests = true,
	DailyStreak = true,
	LastDailyDay = true,
	Boosts = true,
	Settings = true,
	Kills = true,
}

local SETTINGS = {
	MusicVolume = "number",
	SFXVolume = "number",
	DamageNumbers = "boolean",
	Effects = "boolean",
	ShowTips = "boolean",
}

local function snapshot(player)
	local data = PlayerData.Get(player)
	if not data then
		return nil
	end
	local today = os.time() // 86400
	return {
		ServerTime = os.time(),
		Inventory = data.Inventory,
		EquippedTool = data.EquippedTool,
		Quests = data.Quests,
		QuestCooldowns = data.QuestCooldowns,
		CompletedQuests = data.CompletedQuests,
		Boosts = data.Boosts,
		Settings = data.Settings,
		Kills = data.Kills,
		Daily = {
			Streak = data.DailyStreak,
			CanClaim = data.LastDailyDay < today,
			-- the streak continues if you claimed yesterday or today
			StreakAlive = data.LastDailyDay >= today - 1,
			NextReset = (today + 1) * 86400,
		},
	}
end

-- Send at most a few times a second, even if lots of things change at once
local pending = {}
local function queue(player)
	if pending[player] then
		return
	end
	pending[player] = true
	task.delay(0.15, function()
		pending[player] = nil
		local state = snapshot(player)
		if state then
			Remotes.Push(player, "State", state)
		end
	end)
end

PlayerData.Changed:Connect(function(player, key)
	if SNAPSHOT_KEYS[key] then
		queue(player)
	end
end)

Remotes.On("GetState", function(player)
	PlayerData.WaitFor(player)
	return snapshot(player)
end)

Remotes.On("SaveSettings", function(player, settings)
	local data = PlayerData.Get(player)
	if not data or type(settings) ~= "table" then
		return { Ok = false }
	end
	local clean = {}
	for key, kind in SETTINGS do
		local value = settings[key]
		if type(value) == kind then
			if kind == "number" then
				value = math.clamp(value, 0, 1)
			end
			clean[key] = value
		end
	end
	data.Settings = clean
	PlayerData.MarkChanged(player, "Settings")
	return { Ok = true }
end)

Players.PlayerRemoving:Connect(function(player)
	pending[player] = nil
end)
