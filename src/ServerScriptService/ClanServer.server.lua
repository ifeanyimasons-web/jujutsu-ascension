-- ClanServer (Script) — put in ServerScriptService
-- Does the actual clan rolls on the server (so exploiters can't pick their clan) and saves them.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClanConfig = require(ReplicatedStorage:WaitForChild("ClanConfig"))

local SPIN_COOLDOWN = 1.5 -- seconds between spins
local AUTOSAVE_INTERVAL = 30

local store
do
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, "JJA_Clans_v1")
	if ok then
		store = result
	else
		warn("[Clans] DataStore unavailable, clans will not save:", result)
	end
end

-- Remotes the menu uses
local remotes = Instance.new("Folder")
remotes.Name = "ClanRemotes"
local getClanData = Instance.new("RemoteFunction")
getClanData.Name = "GetClanData"
getClanData.Parent = remotes
local spinClan = Instance.new("RemoteFunction")
spinClan.Name = "SpinClan"
spinClan.Parent = remotes
remotes.Parent = ReplicatedStorage

local profiles = {} -- [Player] = { Clan, Spins, Loaded, Dirty, LastSpin }
local rng = Random.new()

local function dataKey(player)
	return "Player_" .. player.UserId
end

local function rollClan()
	local total = 0
	for _, rarity in ClanConfig.Rarities do
		total += rarity.Chance
	end

	local roll = rng:NextNumber(0, total)
	local picked = ClanConfig.Rarities[1]
	for _, rarity in ClanConfig.Rarities do
		roll -= rarity.Chance
		if roll <= 0 then
			picked = rarity
			break
		end
	end

	local pool = {}
	for _, clan in ClanConfig.Clans do
		if clan.Rarity == picked.Name then
			table.insert(pool, clan)
		end
	end
	return pool[rng:NextInteger(1, #pool)]
end

local function save(player)
	local profile = profiles[player]
	if not profile or not profile.Loaded or not profile.Dirty or not store then
		return
	end
	local ok, err = pcall(store.SetAsync, store, dataKey(player), {
		Clan = profile.Clan,
		Spins = profile.Spins,
	})
	if ok then
		profile.Dirty = false
	else
		warn("[Clans] Save failed for " .. player.Name .. ": " .. tostring(err))
	end
end

local function onPlayerAdded(player)
	local saved, loaded = nil, false
	if store then
		for _ = 1, 3 do
			local ok, result = pcall(store.GetAsync, store, dataKey(player))
			if ok then
				saved, loaded = result, true
				break
			end
			warn("[Clans] Load failed for " .. player.Name .. ": " .. tostring(result))
			task.wait(1)
		end
	end
	if player.Parent ~= Players then
		return
	end

	saved = type(saved) == "table" and saved or {}
	local profile = {
		Clan = saved.Clan,
		Spins = saved.Spins or ClanConfig.StartingSpins,
		Loaded = loaded, -- if loading failed we never save, so a real save can't get wiped
		Dirty = false,
		LastSpin = 0,
	}
	profiles[player] = profile
	if profile.Clan then
		player:SetAttribute("Clan", profile.Clan)
	end
end

local function waitForProfile(player)
	local start = os.clock()
	while not profiles[player] and player.Parent == Players and os.clock() - start < 15 do
		task.wait(0.1)
	end
	return profiles[player]
end

getClanData.OnServerInvoke = function(player)
	local profile = waitForProfile(player)
	if not profile then
		return nil
	end
	return { Clan = profile.Clan, Spins = profile.Spins }
end

spinClan.OnServerInvoke = function(player)
	local profile = waitForProfile(player)
	if not profile then
		return { Ok = false, Message = "Still loading, try again" }
	end
	if os.clock() - profile.LastSpin < SPIN_COOLDOWN then
		return { Ok = false, Message = "Slow down!" }
	end
	if profile.Spins <= 0 then
		return { Ok = false, Message = "No spins left!" }
	end

	profile.LastSpin = os.clock()
	profile.Spins -= 1
	local clan = rollClan()
	profile.Clan = clan.Name
	profile.Dirty = true
	player:SetAttribute("Clan", clan.Name)

	return { Ok = true, Clan = clan.Name, Spins = profile.Spins }
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	save(player)
	profiles[player] = nil
end)

game:BindToClose(function()
	local pending = 0
	for _, player in Players:GetPlayers() do
		pending += 1
		task.spawn(function()
			save(player)
			pending -= 1
		end)
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.1)
	end
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for _, player in Players:GetPlayers() do
			task.spawn(save, player)
		end
	end
end)
