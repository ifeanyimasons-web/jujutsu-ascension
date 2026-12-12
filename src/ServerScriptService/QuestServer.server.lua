-- QuestServer (Script, ServerScriptService)
-- Spawns the NPCs (quest givers + shop) and tracks quest progress. Quests live in QuestConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local Core = require(ServerScriptService:WaitForChild("CombatCore"))
local Remotes = require(ServerScriptService:WaitForChild("Remotes"))
local QuestConfig = require(ReplicatedStorage:WaitForChild("QuestConfig"))

local Quests = QuestConfig.Quests

local function fail(message)
	return { Ok = false, Message = message }
end

local function countActive(data)
	local count = 0
	for _ in data.Quests do
		count += 1
	end
	return count
end

---------------------------------------------------------------------
-- COMPLETING QUESTS
---------------------------------------------------------------------
local function complete(player, questId)
	local data = PlayerData.Get(player)
	local quest = Quests[questId]
	if not data or not quest or data.Quests[questId] == nil then
		return
	end
	data.Quests[questId] = nil
	if quest.Repeatable then
		data.QuestCooldowns[questId] = os.time() + (quest.Cooldown or 600)
	else
		data.CompletedQuests[questId] = true
	end
	PlayerData.MarkChanged(player, "Quests")
	PlayerData.MarkChanged(player, "CompletedQuests")
	PlayerData.MarkChanged(player, "QuestCooldowns")
	local parts = PlayerData.GrantRewards(player, quest.Rewards)
	PlayerData.Notify(
		player,
		"QUEST COMPLETE: " .. quest.Name .. (#parts > 0 and ("   " .. table.concat(parts, ", ")) or ""),
		Color3.fromRGB(120, 255, 160),
		"Reward"
	)
end

local function addProgress(player, questType, target, amount)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local finished = {}
	local changedAny = false
	for questId, progress in data.Quests do
		local quest = Quests[questId]
		if quest and quest.Type == questType then
			local matches = quest.Target == nil or quest.Target == "Any" or quest.Target == target
			if matches then
				if questType == "ReachLevel" then
					data.Quests[questId] = math.max(progress, amount)
				else
					data.Quests[questId] = progress + amount
				end
				changedAny = true
				if data.Quests[questId] >= quest.Amount then
					table.insert(finished, questId)
				end
			end
		end
	end
	if changedAny then
		PlayerData.MarkChanged(player, "Quests")
	end
	for _, questId in finished do
		complete(player, questId)
	end
end

PlayerData.GameEvent:Connect(function(player, eventName, value)
	if eventName == "KillCurse" then
		addProgress(player, "KillCurse", value, 1)
	elseif eventName == "PvPKill" then
		addProgress(player, "PvPKill", nil, 1)
	elseif eventName == "LevelUp" then
		addProgress(player, "ReachLevel", nil, value)
	elseif eventName == "UseItem" then
		addProgress(player, "UseItem", value, 1)
	end
end)

---------------------------------------------------------------------
-- REQUESTS FROM THE QUEST MENU
---------------------------------------------------------------------
Remotes.On("AcceptQuest", function(player, questId)
	local data = PlayerData.Get(player)
	local quest = type(questId) == "string" and Quests[questId]
	if not data or not quest then
		return fail("Unknown quest")
	end
	if data.Quests[questId] ~= nil then
		return fail("You already have this quest")
	end
	if not quest.Repeatable and data.CompletedQuests[questId] then
		return fail("You already finished this quest")
	end
	if (data.QuestCooldowns[questId] or 0) > os.time() then
		return fail("Come back later for this quest")
	end
	if data.Level < (quest.MinLevel or 1) then
		return fail("Requires level " .. quest.MinLevel)
	end
	if countActive(data) >= QuestConfig.MaxActiveQuests then
		return fail(("You can only have %d quests at once"):format(QuestConfig.MaxActiveQuests))
	end
	data.Quests[questId] = 0
	PlayerData.MarkChanged(player, "Quests")
	-- Level quests might already be done
	if quest.Type == "ReachLevel" then
		addProgress(player, "ReachLevel", nil, data.Level)
	end
	return { Ok = true, Message = "Quest accepted: " .. quest.Name }
end)

Remotes.On("AbandonQuest", function(player, questId)
	local data = PlayerData.Get(player)
	if not data or type(questId) ~= "string" or data.Quests[questId] == nil then
		return fail("You don't have that quest")
	end
	data.Quests[questId] = nil
	PlayerData.MarkChanged(player, "Quests")
	return { Ok = true, Message = "Quest abandoned" }
end)

---------------------------------------------------------------------
-- NPCs
---------------------------------------------------------------------
local npcFolder = workspace:FindFirstChild("NPCs") or Instance.new("Folder")
npcFolder.Name = "NPCs"
npcFolder.Parent = workspace

local function spawnNPC(info)
	local ok, model = pcall(
		Players.CreateHumanoidModelFromDescription,
		Players,
		Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R6
	)
	if not ok then
		warn("[NPC] Couldn't create " .. info.Name .. ": " .. tostring(model))
		return
	end
	model.Name = info.Name
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			if info.Color and part.Name ~= "Head" then
				part.Color = info.Color
			end
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.MaxHealth = 1e6
	humanoid.Health = 1e6
	model:SetAttribute("IsNPC", true)

	-- Position: a part in Workspace.NPCSpots with the NPC's name, else the config position
	local spots = workspace:FindFirstChild("NPCSpots")
	local spot = spots and spots:FindFirstChild(info.Name)
	if spot and spot:IsA("BasePart") then
		spot.Transparency = 1
		spot.CanCollide = false
		Core.PlaceOnGround(model, spot.Position, spot.CFrame.Rotation)
	else
		Core.PlaceOnGround(model, info.Position or Vector3.new(0, 3, 0))
	end

	local head = model:FindFirstChild("Head")
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(200, 50)
	billboard.StudsOffset = Vector3.new(0, 2.6, 0)
	billboard.MaxDistance = 70
	billboard.Adornee = head
	billboard.Parent = model
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0.55, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBlack
	nameLabel.TextScaled = true
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0.3
	nameLabel.Text = info.Name
	nameLabel.Parent = billboard
	local roleLabel = Instance.new("TextLabel")
	roleLabel.Position = UDim2.fromScale(0, 0.55)
	roleLabel.Size = UDim2.new(1, 0, 0.45, 0)
	roleLabel.BackgroundTransparency = 1
	roleLabel.Font = Enum.Font.GothamBold
	roleLabel.TextScaled = true
	roleLabel.TextColor3 = info.Role == "Shop" and Color3.fromRGB(120, 230, 140) or Color3.fromRGB(255, 215, 90)
	roleLabel.TextStrokeTransparency = 0.3
	roleLabel.Text = info.Role == "Shop" and "[ SHOP ]" or "[ ! QUESTS ]"
	roleLabel.Parent = billboard

	-- The client opens the right menu when this prompt is used
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = info.Role == "Shop" and "Shop" or "Talk"
	prompt.ObjectText = info.Name
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("OpenPanel", info.Role)
	prompt:SetAttribute("NPC", info.Name)
	prompt.Parent = model:FindFirstChild("HumanoidRootPart") or head

	model.Parent = npcFolder
end

for _, info in QuestConfig.NPCs do
	task.spawn(spawnNPC, info)
end

-- Quests taken before reaching a level still count levels gained offline
Players.PlayerAdded:Connect(function(player)
	local data = PlayerData.WaitFor(player)
	if data then
		addProgress(player, "ReachLevel", nil, data.Level)
	end
end)
