-- CTServer (Script) — put in ServerScriptService
-- Does the cursed technique rolls on the server (so exploiters can't pick their CT) and saves them.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CTConfig = require(ReplicatedStorage:WaitForChild("CTConfig"))

local SPIN_COOLDOWN = 1.5 -- seconds between spins
local AUTOSAVE_INTERVAL = 30

local store
do
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, "JJA_CTs_v1")
	if ok then
		store = result
	else
		warn("[CT] DataStore unavailable, techniques will not save:", result)
	end
end

-- Remotes the menu uses
local remotes = Instance.new("Folder")
remotes.Name = "CTRemotes"
local getCTData = Instance.new("RemoteFunction")
getCTData.Name = "GetCTData"
getCTData.Parent = remotes
local spinCT = Instance.new("RemoteFunction")
spinCT.Name = "SpinCT"
spinCT.Parent = remotes
remotes.Parent = ReplicatedStorage

local profiles = {} -- [Player] = { Technique, Spins, Loaded, Dirty, LastSpin }
local rng = Random.new()

local function dataKey(player)
	return "Player_" .. player.UserId
end

local function rollTechnique()
	-- Only grades that actually have techniques can be rolled
	local available, total = {}, 0
	for _, rarity in CTConfig.Rarities do
		local pool = {}
		for _, technique in CTConfig.Techniques do
			if technique.Rarity == rarity.Name then
				table.insert(pool, technique)
			end
		end
		if #pool > 0 then
			table.insert(available, { Rarity = rarity, Pool = pool })
			total += rarity.Chance
		end
	end

	local roll = rng:NextNumber(0, total)
	local picked = available[1]
	for _, entry in available do
		roll -= entry.Rarity.Chance
		if roll <= 0 then
			picked = entry
			break
		end
	end
	return picked.Pool[rng:NextInteger(1, #picked.Pool)]
end

local function save(player)
	local profile = profiles[player]
	if not profile or not profile.Loaded or not profile.Dirty or not store then
		return
	end
	local ok, err = pcall(store.SetAsync, store, dataKey(player), {
		Technique = profile.Technique,
		Spins = profile.Spins,
	})
	if ok then
		profile.Dirty = false
	else
		warn("[CT] Save failed for " .. player.Name .. ": " .. tostring(err))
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
			warn("[CT] Load failed for " .. player.Name .. ": " .. tostring(result))
			task.wait(1)
		end
	end
	if player.Parent ~= Players then
		return
	end

	saved = type(saved) == "table" and saved or {}
	local profile = {
		Technique = saved.Technique,
		Spins = saved.Spins or CTConfig.StartingSpins,
		Loaded = loaded, -- if loading failed we never save, so a real save can't get wiped
		Dirty = false,
		LastSpin = 0,
	}
	profiles[player] = profile
	if profile.Technique then
		player:SetAttribute("Technique", profile.Technique)
	end
end

local function waitForProfile(player)
	local start = os.clock()
	while not profiles[player] and player.Parent == Players and os.clock() - start < 15 do
		task.wait(0.1)
	end
	return profiles[player]
end

getCTData.OnServerInvoke = function(player)
	local profile = waitForProfile(player)
	if not profile then
		return nil
	end
	return { Technique = profile.Technique, Spins = profile.Spins }
end

spinCT.OnServerInvoke = function(player)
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
	local technique = rollTechnique()
	profile.Technique = technique.Name
	profile.Dirty = true
	player:SetAttribute("Technique", technique.Name)

	return { Ok = true, Technique = technique.Name, Spins = profile.Spins }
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
