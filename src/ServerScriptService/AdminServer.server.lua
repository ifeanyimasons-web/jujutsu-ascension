-- AdminServer (Script, ServerScriptService)
-- Chat commands for testing. Only work for the game's owner (or group owner), people in ADMINS,
-- and everyone while testing in Studio. Type them in chat, starting with ! (or /).
--
--   !level 50            set your level
--   !xp 1000             give XP
--   !yen 5000            give Yen
--   !spins 10            give 10 clan + 10 CT spins
--   !item Playful Cloud 1   give an item
--   !clan Gojo           set your clan
--   !ct Limitless        set your cursed technique
--   !raid                start a raid boss now
--   !heal                full health + CE
--   !resetdaily          lets you claim the daily reward again

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local Progression = require(ReplicatedStorage:WaitForChild("ProgressionConfig"))
local ClanConfig = require(ReplicatedStorage:WaitForChild("ClanConfig"))
local CTConfig = require(ReplicatedStorage:WaitForChild("CTConfig"))
local ItemConfig = require(ReplicatedStorage:WaitForChild("ItemConfig"))

-- Add UserIds of people who should be admins
local ADMINS = {
	-- 123456789,
}

local function isAdmin(player)
	if RunService:IsStudio() or table.find(ADMINS, player.UserId) then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
	return ok and rank >= 255
end

-- Lets the raid start from a command (EnemyServer listens for this)
local raidSignal = ServerScriptService:FindFirstChild("StartRaid")
if not raidSignal then
	raidSignal = Instance.new("BindableEvent")
	raidSignal.Name = "StartRaid"
	raidSignal.Parent = ServerScriptService
end

local function findByName(list, name)
	name = string.lower(name)
	for _, entry in list do
		if string.lower(entry.Name) == name then
			return entry.Name
		end
	end
	return nil
end

local commands = {}

commands.level = function(player, args)
	local level = math.clamp(tonumber(args[1]) or 1, 1, Progression.MaxLevel)
	PlayerData.Set(player, "XP", 0)
	PlayerData.Set(player, "Level", math.floor(level))
	return "Level set to " .. math.floor(level)
end
commands.xp = function(player, args)
	PlayerData.AddXP(player, tonumber(args[1]) or 0)
	return "Gave XP"
end
commands.yen = function(player, args)
	PlayerData.AddYen(player, math.max(0, tonumber(args[1]) or 0))
	return "Gave Yen"
end
commands.spins = function(player, args)
	local amount = tonumber(args[1]) or 10
	PlayerData.Increment(player, "ClanSpins", amount)
	PlayerData.Increment(player, "CTSpins", amount)
	return "Gave spins"
end
commands.item = function(player, args)
	local amount = tonumber(args[#args]) or 1
	if tonumber(args[#args]) then
		table.remove(args)
	end
	local wanted = string.lower(table.concat(args, " "))
	for name in ItemConfig.Items do
		if string.lower(name) == wanted then
			PlayerData.AddItem(player, name, amount)
			return ("Gave %dx %s"):format(amount, name)
		end
	end
	return "No item called '" .. wanted .. "'"
end
commands.clan = function(player, args)
	local name = findByName(ClanConfig.Clans, table.concat(args, " "))
	if not name then
		return "No clan with that name"
	end
	PlayerData.Set(player, "Clan", name)
	return "Clan set to " .. name
end
commands.ct = function(player, args)
	local name = findByName(CTConfig.Techniques, table.concat(args, " "))
	if not name then
		return "No technique with that name"
	end
	PlayerData.Set(player, "Technique", name)
	return "Technique set to " .. name
end
commands.raid = function()
	raidSignal:Fire()
	return "Starting a raid"
end
commands.heal = function(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = humanoid.MaxHealth
		character:SetAttribute("CE", character:GetAttribute("MaxCE") or 0)
	end
	return "Healed"
end
commands.resetdaily = function(player)
	PlayerData.Set(player, "LastDailyDay", 0)
	return "Daily reward reset"
end

local function onChatted(player, message)
	local first = string.sub(message, 1, 1)
	if (first ~= "!" and first ~= "/") or not isAdmin(player) then
		return
	end
	local args = string.split(string.sub(message, 2), " ")
	local name = string.lower(table.remove(args, 1) or "")
	local command = commands[name]
	if not command then
		return
	end
	local ok, result = pcall(command, player, args)
	PlayerData.Notify(player, "[Admin] " .. tostring(result), Color3.fromRGB(150, 200, 255))
	if not ok then
		warn("[Admin] /" .. name .. " errored: " .. tostring(result))
	end
end

local function onPlayerAdded(player)
	player.Chatted:Connect(function(message)
		onChatted(player, message)
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
