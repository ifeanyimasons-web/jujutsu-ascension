-- PlayerData (ModuleScript, ServerScriptService)
-- One save for everything: level, XP, Yen, spins, clan, cursed technique, redeemed codes.
-- Other server scripts use this module; it is shared, so all of them see the same data.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progression = require(ReplicatedStorage:WaitForChild("ProgressionConfig"))

local PlayerData = {}

local STORE_NAME = "JJA_PlayerData_v1"
local OLD_CLAN_STORE = "JJA_Clans_v1" -- from before everything was in one save
local OLD_CT_STORE = "JJA_CTs_v1"
local AUTOSAVE_INTERVAL = 60

local function defaultData()
	return {
		Level = 1,
		XP = 0,
		Yen = Progression.StartingYen,
		ClanSpins = Progression.StartingClanSpins,
		CTSpins = Progression.StartingCTSpins,
		Clan = nil,
		Technique = nil,
		Codes = {}, -- [CODE] = true
		Kills = 0,
		Evolution = 0, -- hidden progress counter
	}
end

---------------------------------------------------------------------
-- REMOTES (notifications to players)
---------------------------------------------------------------------
local remotes = ReplicatedStorage:FindFirstChild("GameRemotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "GameRemotes"
	remotes.Parent = ReplicatedStorage
end
local notifyRemote = remotes:FindFirstChild("Notify")
if not notifyRemote then
	notifyRemote = Instance.new("RemoteEvent")
	notifyRemote.Name = "Notify"
	notifyRemote.Parent = remotes
end

function PlayerData.Notify(player, text, color)
	notifyRemote:FireClient(player, text, color)
end

function PlayerData.NotifyAll(text, color)
	notifyRemote:FireAllClients(text, color)
end

---------------------------------------------------------------------
-- STORAGE
---------------------------------------------------------------------
local function getStore(name)
	local ok, store = pcall(DataStoreService.GetDataStore, DataStoreService, name)
	if ok then
		return store
	end
	warn("[PlayerData] DataStore unavailable, progress will not save: " .. tostring(store))
	return nil
end

local store = getStore(STORE_NAME)
local oldClanStore = store and getStore(OLD_CLAN_STORE)
local oldCTStore = store and getStore(OLD_CT_STORE)

local profiles = {} -- [Player] = { Data, Loaded, Dirty }
local changed = Instance.new("BindableEvent")
PlayerData.Changed = changed.Event -- (player, key)

local function dataKey(player)
	return "Player_" .. player.UserId
end

local function getAsync(dataStore, key)
	for attempt = 1, 3 do
		local ok, result = pcall(dataStore.GetAsync, dataStore, key)
		if ok then
			return true, result
		end
		warn(("[PlayerData] Load attempt %d failed: %s"):format(attempt, tostring(result)))
		task.wait(1)
	end
	return false, nil
end

---------------------------------------------------------------------
-- SYNC TO PLAYER (attributes + leaderboard)
---------------------------------------------------------------------
local function sync(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local data = profile.Data
	local grade = Progression.GetGrade(data.Level)

	player:SetAttribute("Level", data.Level)
	player:SetAttribute("XP", data.XP)
	player:SetAttribute("XPToNext", Progression.XPForLevel(data.Level))
	player:SetAttribute("Yen", data.Yen)
	player:SetAttribute("Grade", grade.Name)
	player:SetAttribute("Clan", data.Clan)
	player:SetAttribute("Technique", data.Technique)

	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		leaderstats.Level.Value = data.Level
		leaderstats.Grade.Value = grade.Name
	end
end

---------------------------------------------------------------------
-- PUBLIC API
---------------------------------------------------------------------
function PlayerData.Get(player)
	local profile = profiles[player]
	return profile and profile.Data or nil
end

function PlayerData.WaitFor(player, timeout)
	local start = os.clock()
	while not profiles[player] and player.Parent == Players and os.clock() - start < (timeout or 15) do
		task.wait(0.1)
	end
	return PlayerData.Get(player)
end

function PlayerData.Set(player, key, value)
	local profile = profiles[player]
	if not profile then
		return
	end
	profile.Data[key] = value
	profile.Dirty = true
	sync(player)
	changed:Fire(player, key)
end

function PlayerData.Increment(player, key, amount)
	local data = PlayerData.Get(player)
	if not data then
		return nil
	end
	PlayerData.Set(player, key, (data[key] or 0) + amount)
	return data[key]
end

-- Returns false (and changes nothing) if they can't afford it
function PlayerData.AddYen(player, amount)
	local data = PlayerData.Get(player)
	if not data or data.Yen + amount < 0 then
		return false
	end
	PlayerData.Set(player, "Yen", data.Yen + math.floor(amount))
	return true
end

function PlayerData.AddXP(player, amount)
	local profile = profiles[player]
	if not profile then
		return
	end
	local data = profile.Data
	if data.Level >= Progression.MaxLevel then
		return
	end

	local oldGrade = Progression.GetGrade(data.Level).Name
	data.XP += math.floor(amount)
	local leveled = false
	while data.Level < Progression.MaxLevel and data.XP >= Progression.XPForLevel(data.Level) do
		data.XP -= Progression.XPForLevel(data.Level)
		data.Level += 1
		leveled = true
	end
	if data.Level >= Progression.MaxLevel then
		data.XP = 0
	end
	profile.Dirty = true
	sync(player)

	if leveled then
		changed:Fire(player, "Level")
		PlayerData.Notify(player, "LEVEL UP!  Level " .. data.Level, Color3.fromRGB(255, 215, 80))
		local newGrade = Progression.GetGrade(data.Level)
		if newGrade.Name ~= oldGrade then
			PlayerData.Notify(player, "PROMOTED TO " .. string.upper(newGrade.Name) .. " SORCERER", newGrade.Color)
			PlayerData.NotifyAll(player.DisplayName .. " is now a " .. newGrade.Name .. " sorcerer!", newGrade.Color)
		end
		if data.Level == Progression.UltimateUnlockLevel then
			PlayerData.Notify(player, "Your ultimate (V) is unlocked!", Color3.fromRGB(255, 80, 120))
		end
	end
	changed:Fire(player, "XP")
end

---------------------------------------------------------------------
-- LOAD / SAVE
---------------------------------------------------------------------
local function save(player)
	local profile = profiles[player]
	if not profile or not profile.Loaded or not profile.Dirty or not store then
		return
	end
	local ok, err = pcall(store.SetAsync, store, dataKey(player), profile.Data, { player.UserId })
	if ok then
		profile.Dirty = false
	else
		warn("[PlayerData] Save failed for " .. player.Name .. ": " .. tostring(err))
	end
end

local function load(player)
	local data, loaded = nil, false
	local isNew = false
	if store then
		local ok, result = getAsync(store, dataKey(player))
		if ok then
			loaded = true
			data = result
			isNew = data == nil
		end
	end

	local fresh = defaultData()
	data = type(data) == "table" and data or fresh
	for key, value in fresh do
		if data[key] == nil then
			data[key] = value
		end
	end

	-- Bring over clans/techniques/spins saved by the older separate saves
	if loaded and isNew then
		if oldClanStore then
			local ok, old = getAsync(oldClanStore, dataKey(player))
			if ok and type(old) == "table" then
				data.Clan = old.Clan
				data.ClanSpins = old.Spins or data.ClanSpins
			end
		end
		if oldCTStore then
			local ok, old = getAsync(oldCTStore, dataKey(player))
			if ok and type(old) == "table" then
				data.Technique = old.Technique
				data.CTSpins = old.Spins or data.CTSpins
			end
		end
	end

	-- Loaded = false means loading failed: we never save, so a real save can't be wiped
	return { Data = data, Loaded = loaded, Dirty = isNew }
end

local function onPlayerAdded(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local level = Instance.new("IntValue")
	level.Name = "Level"
	level.Value = 1
	level.Parent = leaderstats
	local grade = Instance.new("StringValue")
	grade.Name = "Grade"
	grade.Value = "Grade 4"
	grade.Parent = leaderstats
	leaderstats.Parent = player

	local profile = load(player)
	if player.Parent ~= Players then
		return
	end
	profiles[player] = profile
	sync(player)
	changed:Fire(player, "Loaded")
	if not profile.Loaded and store then
		PlayerData.Notify(player, "Couldn't load your save. Progress this session won't be saved.", Color3.fromRGB(255, 90, 90))
	end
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

return PlayerData
