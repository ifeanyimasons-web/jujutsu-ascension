-- CodesServer (Script, ServerScriptService)
-- Handles the CODES tab in the menu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local Codes = require(ServerScriptService:WaitForChild("CodesConfig"))

local REDEEM_COOLDOWN = 1

local REWARD_NAMES = {
	ClanSpins = "Clan Spins",
	CTSpins = "CT Spins",
	Yen = "Yen",
	XP = "XP",
}
local REWARD_ORDER = { "ClanSpins", "CTSpins", "Yen", "XP" }

-- Codes are matched without caring about upper/lower case or spaces
local normalized = {}
for name, info in Codes do
	normalized[string.upper((name:gsub("%s", "")))] = info
end

local folder = Instance.new("Folder")
folder.Name = "CodesRemotes"
local redeem = Instance.new("RemoteFunction")
redeem.Name = "RedeemCode"
redeem.Parent = folder
folder.Parent = ReplicatedStorage

local lastTry = {}

local function isExpired(info)
	local expires = info.Expires
	if not expires then
		return false
	end
	local endTime = os.time({
		year = expires.Year,
		month = expires.Month,
		day = expires.Day,
		hour = 23,
		min = 59,
		sec = 59,
	})
	return os.time() > endTime
end

redeem.OnServerInvoke = function(player, rawCode)
	if type(rawCode) ~= "string" or #rawCode > 50 then
		return { Ok = false, Message = "Invalid code" }
	end
	local now = os.clock()
	if lastTry[player] and now - lastTry[player] < REDEEM_COOLDOWN then
		return { Ok = false, Message = "Slow down!" }
	end
	lastTry[player] = now

	local data = PlayerData.WaitFor(player)
	if not data then
		return { Ok = false, Message = "Still loading, try again" }
	end

	local code = string.upper((rawCode:gsub("%s", "")))
	local info = normalized[code]
	if not info or info.Active == false then
		return { Ok = false, Message = "That code doesn't exist" }
	end
	if isExpired(info) then
		return { Ok = false, Message = "That code has expired" }
	end
	if data.Codes[code] then
		return { Ok = false, Message = "You already redeemed this code" }
	end

	-- Mark it first so spamming can't redeem twice
	local redeemed = table.clone(data.Codes)
	redeemed[code] = true
	PlayerData.Set(player, "Codes", redeemed)

	local parts = {}
	local rewards = info.Rewards or {}
	for _, key in REWARD_ORDER do
		local amount = rewards[key]
		if type(amount) == "number" and amount > 0 then
			if key == "XP" then
				PlayerData.AddXP(player, amount)
			elseif key == "Yen" then
				PlayerData.AddYen(player, amount)
			else
				PlayerData.Increment(player, key, amount)
			end
			table.insert(parts, ("+%d %s"):format(amount, REWARD_NAMES[key]))
		end
	end

	local message = #parts > 0 and table.concat(parts, ", ") or "Code redeemed!"
	PlayerData.Notify(player, "Code redeemed: " .. message, Color3.fromRGB(120, 255, 160))
	return { Ok = true, Message = message }
end

Players.PlayerRemoving:Connect(function(player)
	lastTry[player] = nil
end)
