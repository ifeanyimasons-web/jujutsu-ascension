-- SpinServer (Script, ServerScriptService)
-- Clan spins and cursed technique spins. Rolls happen here so exploiters can't pick their result.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local Progression = require(ReplicatedStorage:WaitForChild("ProgressionConfig"))
local ClanConfig = require(ReplicatedStorage:WaitForChild("ClanConfig"))
local CTConfig = require(ReplicatedStorage:WaitForChild("CTConfig"))

local SPIN_COOLDOWN = 1.5
local ANNOUNCE_RARITIES = { ["Special Grade"] = true, ["Disaster Grade"] = true, ["Calamity Grade"] = true }

local rng = Random.new()
local lastAction = {} -- [Player] = os.clock()

local function roll(rarities, items)
	-- Only grades that actually have something in them can be rolled
	local available, total = {}, 0
	for _, rarity in rarities do
		local pool = {}
		for _, item in items do
			if item.Rarity == rarity.Name then
				table.insert(pool, item)
			end
		end
		if #pool > 0 then
			table.insert(available, { Rarity = rarity, Pool = pool })
			total += rarity.Chance
		end
	end

	local value = rng:NextNumber(0, total)
	local picked = available[1]
	for _, entry in available do
		value -= entry.Rarity.Chance
		if value <= 0 then
			picked = entry
			break
		end
	end
	return picked.Pool[rng:NextInteger(1, #picked.Pool)], picked.Rarity
end

local function tooFast(player)
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < SPIN_COOLDOWN then
		return true
	end
	lastAction[player] = now
	return false
end

-- kind: { Folder, GetName, SpinName, BuyName, Field, SpinsField, Price, Rarities, Items, Label }
local function setup(kind)
	local folder = Instance.new("Folder")
	folder.Name = kind.Folder
	local getData = Instance.new("RemoteFunction")
	getData.Name = kind.GetName
	getData.Parent = folder
	local spin = Instance.new("RemoteFunction")
	spin.Name = kind.SpinName
	spin.Parent = folder
	local buy = Instance.new("RemoteFunction")
	buy.Name = kind.BuyName
	buy.Parent = folder
	folder.Parent = ReplicatedStorage

	local function reply(data, extra)
		local result = {
			[kind.Field] = data[kind.Field],
			Spins = data[kind.SpinsField],
			Yen = data.Yen,
			Price = kind.Price,
		}
		for key, value in extra or {} do
			result[key] = value
		end
		return result
	end

	getData.OnServerInvoke = function(player)
		local data = PlayerData.WaitFor(player)
		return data and reply(data) or nil
	end

	spin.OnServerInvoke = function(player)
		local data = PlayerData.WaitFor(player)
		if not data then
			return { Ok = false, Message = "Still loading, try again" }
		end
		if tooFast(player) then
			return reply(data, { Ok = false, Message = "Slow down!" })
		end
		if data[kind.SpinsField] <= 0 then
			return reply(data, { Ok = false, Message = "No spins left! Buy more with Yen." })
		end

		local item, rarity = roll(kind.Rarities, kind.Items)
		PlayerData.Increment(player, kind.SpinsField, -1)
		PlayerData.Set(player, kind.Field, item.Name)

		if ANNOUNCE_RARITIES[rarity.Name] then
			-- Wait for the spin animation to finish before telling everyone
			task.delay(3.5, function()
				PlayerData.NotifyAll(
					("%s rolled %s (%s %s)!"):format(player.DisplayName, item.Name, rarity.Name, kind.Label),
					rarity.Color
				)
			end)
		end
		return reply(data, { Ok = true })
	end

	buy.OnServerInvoke = function(player)
		local data = PlayerData.WaitFor(player)
		if not data then
			return { Ok = false, Message = "Still loading, try again" }
		end
		if tooFast(player) then
			return reply(data, { Ok = false, Message = "Slow down!" })
		end
		if not PlayerData.AddYen(player, -kind.Price) then
			return reply(data, { Ok = false, Message = ("Not enough Yen (need %d)"):format(kind.Price) })
		end
		PlayerData.Increment(player, kind.SpinsField, 1)
		return reply(data, { Ok = true, Message = "+1 spin!" })
	end
end

setup({
	Folder = "ClanRemotes",
	GetName = "GetClanData",
	SpinName = "SpinClan",
	BuyName = "BuyClanSpin",
	Field = "Clan",
	SpinsField = "ClanSpins",
	Price = Progression.ClanSpinPrice,
	Rarities = ClanConfig.Rarities,
	Items = ClanConfig.Clans,
	Label = "clan",
})

setup({
	Folder = "CTRemotes",
	GetName = "GetCTData",
	SpinName = "SpinCT",
	BuyName = "BuyCTSpin",
	Field = "Technique",
	SpinsField = "CTSpins",
	Price = Progression.CTSpinPrice,
	Rarities = CTConfig.Rarities,
	Items = CTConfig.Techniques,
	Label = "technique",
})

game:GetService("Players").PlayerRemoving:Connect(function(player)
	lastAction[player] = nil
end)
