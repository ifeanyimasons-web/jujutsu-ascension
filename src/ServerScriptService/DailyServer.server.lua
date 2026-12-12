-- DailyServer (Script, ServerScriptService)
-- Daily login rewards with a streak. Rewards live in DailyConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local Remotes = require(ServerScriptService:WaitForChild("Remotes"))
local DailyConfig = require(ReplicatedStorage:WaitForChild("DailyConfig"))

local function today()
	return os.time() // 86400
end

local function scaled(rewards, multiplier)
	if multiplier == 1 then
		return rewards
	end
	local result = table.clone(rewards)
	if result.Yen then
		result.Yen = math.floor(result.Yen * multiplier)
	end
	if result.Items then
		local items = {}
		for name, amount in result.Items do
			items[name] = math.floor(amount * multiplier)
		end
		result.Items = items
	end
	return result
end

Remotes.On("ClaimDaily", function(player)
	local data = PlayerData.Get(player)
	if not data then
		return { Ok = false, Message = "Still loading" }
	end
	local day = today()
	if data.LastDailyDay >= day then
		return { Ok = false, Message = "Already claimed today. Come back tomorrow!" }
	end

	-- Keep the streak if they claimed yesterday, otherwise back to day 1
	local streak = (data.LastDailyDay == day - 1) and data.DailyStreak or 0
	streak += 1
	local index = ((streak - 1) % #DailyConfig.Rewards) + 1
	data.DailyStreak = streak
	data.LastDailyDay = day
	PlayerData.MarkChanged(player, "DailyStreak")
	PlayerData.MarkChanged(player, "LastDailyDay")

	local multiplier = player:GetAttribute("Pass_VIP") and DailyConfig.VIPMultiplier or 1
	local parts = PlayerData.GrantRewards(player, scaled(DailyConfig.Rewards[index], multiplier))
	local message = ("Day %d reward: %s"):format(index, table.concat(parts, ", "))
	PlayerData.Notify(player, message, Color3.fromRGB(255, 215, 90), "Reward")
	return { Ok = true, Message = message, Day = index }
end)

-- Remind players who haven't claimed yet
Players.PlayerAdded:Connect(function(player)
	local data = PlayerData.WaitFor(player)
	if data and data.LastDailyDay < today() then
		task.wait(8)
		if player.Parent == Players then
			PlayerData.Notify(player, "Your daily reward is ready! Open DAILY to claim it.", Color3.fromRGB(255, 215, 90))
		end
	end
end)
