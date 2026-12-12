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

-- Adds an anchored part stuck to the head (hair, blindfold)
local function headPart(model, head, size, offset, color, shape)
	local part = Instance.new("Part")
	part.Name = "Look"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Material = Enum.Material.SmoothPlastic
	part.Shape = shape or Enum.PartType.Block
	part.Color = color
	part.Size = size
	part.CFrame = head.CFrame * offset
	part.Parent = model
	return part
end

local function addLook(model, info)
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	if info.Hair then
		-- Main hair, plus spikes sticking up and back
		headPart(model, head, Vector3.new(2.1, 0.55, 1.15), CFrame.new(0, 0.4, 0.02), info.Hair)
		local spikes = {
			{ CFrame.new(-0.6, 0.8, 0) * CFrame.Angles(0, 0, math.rad(25)) },
			{ CFrame.new(0, 0.9, 0.05) * CFrame.Angles(math.rad(-15), 0, 0) },
			{ CFrame.new(0.6, 0.8, 0) * CFrame.Angles(0, 0, math.rad(-25)) },
			{ CFrame.new(-0.3, 0.75, 0.4) * CFrame.Angles(math.rad(-35), 0, math.rad(10)) },
			{ CFrame.new(0.3, 0.75, 0.4) * CFrame.Angles(math.rad(-35), 0, math.rad(-10)) },
		}
		for _, spike in spikes do
			headPart(model, head, Vector3.new(0.5, 0.7, 0.5), spike[1], info.Hair)
		end
	end
	if info.Blindfold then
		headPart(model, head, Vector3.new(2.06, 0.32, 1.08), CFrame.new(0, 0.12, 0), info.Blindfold)
		local face = head:FindFirstChildOfClass("Decal")
		if face then
			face:Destroy() -- the blindfold covers the eyes
		end
	end
end

-- Same name check that ignores upper/lower case and spaces ("NPC Models" = "NPCModels")
local function simple(name)
	return string.lower((name:gsub("%s", "")))
end

local function findChildLoose(parent, name)
	local wanted = simple(name)
	for _, child in parent:GetChildren() do
		if simple(child.Name) == wanted then
			return child
		end
	end
	return nil
end

local OUTFIT_CLASSES = { Accessory = true, Accoutrement = true, Hat = true, Shirt = true, Pants = true, ShirtGraphic = true }

local function isRig(model)
	return model ~= nil and model:IsA("Model") and model:FindFirstChildWhichIsA("Humanoid", true) ~= nil
end

-- A model/folder with only accessories and clothes in it (no body): we put them on an NPC body
local function isOutfit(model)
	if not model or isRig(model) then
		return false
	end
	for _, child in model:GetChildren() do
		if OUTFIT_CLASSES[child.ClassName] or child:IsA("BasePart") then
			return true
		end
	end
	return false
end

-- "LeftArm1" -> "leftarm", "Left Arm" -> "leftarm"
local function bodyKey(name)
	return string.lower((name:gsub("[%s%d_]", "")))
end

local BODY_PARTS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

-- Mesh pieces (MeshParts / Parts) named after body parts, like Head1, LeftArm1, Torso1.
-- Each one goes onto its body part and hides the plain part under it.
-- Anything else (hair, face...) keeps its position relative to the Head piece (or Torso piece).
local function wearParts(rig, outfit)
	local pieces = {}
	local byBodyPart = {}
	for _, child in outfit:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(pieces, child)
			for _, bodyName in BODY_PARTS do
				if bodyKey(child.Name) == bodyKey(bodyName) then
					byBodyPart[bodyName] = child
				end
			end
		end
	end
	if #pieces == 0 then
		return
	end

	local function place(piece, cframe)
		local clone = piece:Clone()
		clone.Anchored = true
		clone.CanCollide = false
		clone.CanQuery = false
		clone.CanTouch = false
		for _, joint in clone:GetChildren() do
			if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
				joint:Destroy()
			end
		end
		clone.CFrame = cframe
		clone.Parent = rig
	end

	-- Body pieces onto their body parts. Each keeps the rotation it has in your model compared to
	-- the Torso piece, so you can fix a piece that's turned the wrong way by rotating it in Studio.
	local refPiece = byBodyPart.Torso or byBodyPart.Head
	local refBody = rig:FindFirstChild(byBodyPart.Torso and "Torso" or "Head")
	local matched = {}
	for bodyName, piece in byBodyPart do
		local bodyPart = rig:FindFirstChild(bodyName)
		if bodyPart then
			local rotation = bodyPart.CFrame.Rotation
			if refPiece and refBody then
				local relative = refPiece.CFrame.Rotation:Inverse() * piece.CFrame.Rotation
				rotation = refBody.CFrame.Rotation * relative
			end
			place(piece, CFrame.new(bodyPart.Position) * rotation)
			bodyPart.Transparency = 1
			matched[piece] = true
			if bodyName == "Head" then
				local face = bodyPart:FindFirstChildOfClass("Decal")
				if face then
					face:Destroy()
				end
			end
		end
	end

	-- Everything else follows the head piece (hair, face, hats), or the torso piece
	local anchorPiece = byBodyPart.Head or byBodyPart.Torso
	local anchorBody = rig:FindFirstChild(byBodyPart.Head and "Head" or "Torso")
	for _, piece in pieces do
		if not matched[piece] then
			if anchorPiece and anchorBody then
				place(piece, anchorBody.CFrame * anchorPiece.CFrame:ToObjectSpace(piece.CFrame))
			else
				-- No head/torso piece to measure from: sit it on the head
				local head = rig:FindFirstChild("Head")
				if head then
					place(piece, head.CFrame)
				end
			end
		end
	end
end

-- Looks for your model: an "NPCModels" folder in ReplicatedStorage, ServerStorage or Workspace,
-- or a rig with the NPC's name left straight in Workspace.
-- Returns the model and "Rig" (a full character) or "Outfit" (just accessories / clothes).
local function findCustomModel(npcName)
	for _, container in { ReplicatedStorage, game:GetService("ServerStorage"), workspace } do
		local folder = findChildLoose(container, "NPCModels")
		if folder then
			local model = findChildLoose(folder, npcName)
			if isRig(model) then
				return model, "Rig"
			elseif isOutfit(model) then
				return model, "Outfit"
			elseif model then
				local inside = {}
				for _, child in model:GetChildren() do
					table.insert(inside, child.Name .. " (" .. child.ClassName .. ")")
				end
				warn(
					"[NPC] Found NPCModels."
						.. model.Name
						.. " but can't use it. It has no Humanoid and no Accessories. Inside it: "
						.. table.concat(inside, ", ")
				)
			else
				warn("[NPC] NPCModels has nothing named '" .. npcName .. "'")
			end
		end
	end
	local loose = findChildLoose(workspace, npcName)
	if isRig(loose) and not loose:GetAttribute("IsNPC") and not Players:GetPlayerFromCharacter(loose) then
		return loose, "Rig"
	end
	return nil
end

-- Finds an attachment on the body itself (not inside another accessory)
local function bodyAttachment(rig, name)
	for _, part in rig:GetChildren() do
		if part:IsA("BasePart") then
			local attachment = part:FindFirstChild(name)
			if attachment and attachment:IsA("Attachment") then
				return attachment
			end
		end
	end
	return nil
end

-- Puts every accessory / shirt / pants from `outfit` onto `rig`
local function wearOutfit(rig, outfit)
	wearParts(rig, outfit)
	local head = rig:FindFirstChild("Head")
	for _, item in outfit:GetChildren() do
		if item:IsA("Accoutrement") then
			local accessory = item:Clone()
			local handle = accessory:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				for _, weld in handle:GetChildren() do
					if weld:IsA("JointInstance") or weld:IsA("WeldConstraint") then
						weld:Destroy() -- old welds to the character it came from
					end
				end
				local itemAttachment = handle:FindFirstChildWhichIsA("Attachment")
				local target = itemAttachment and bodyAttachment(rig, itemAttachment.Name)
				if target then
					handle.CFrame = target.WorldCFrame * itemAttachment.CFrame:Inverse()
				elseif head then
					-- Old-style hats with no attachment sit on top of the head
					handle.CFrame = head.CFrame * CFrame.new(0, 0.5, 0) * accessory.AttachmentPoint:Inverse()
				end
				handle.Anchored = true
				handle.CanCollide = false
				handle.CanQuery = false
				handle.CanTouch = false
				accessory.Parent = rig
			end
		elseif item:IsA("Clothing") or item:IsA("ShirtGraphic") or item:IsA("BodyColors") then
			local existing = rig:FindFirstChildOfClass(item.ClassName)
			if existing then
				existing:Destroy()
			end
			item:Clone().Parent = rig
		elseif item:IsA("Decal") and head then
			-- A face
			local face = head:FindFirstChildOfClass("Decal")
			if face then
				face:Destroy()
			end
			item:Clone().Parent = head
		end
	end
end

local function makeNPCModel(info)
	-- A custom model you made wins
	local template, kind = findCustomModel(info.Name)
	if template and kind == "Rig" then
		template.Archivable = true
		local model = template:Clone()
		if template:IsDescendantOf(workspace) then
			template:Destroy() -- it was left in Workspace: use it and remove the loose copy
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		return model
	end

	local ok, model = pcall(
		Players.CreateHumanoidModelFromDescription,
		Players,
		Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R6
	)
	if not ok then
		warn("[NPC] Couldn't create " .. info.Name .. ": " .. tostring(model))
		return nil
	end
	local bodyColors = model:FindFirstChildOfClass("BodyColors")
	if bodyColors then
		bodyColors:Destroy() -- so our colors stick
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			if part.Name == "Head" then
				if info.SkinColor then
					part.Color = info.SkinColor
				end
			elseif info.Color then
				part.Color = info.Color
			end
		end
	end
	if template and kind == "Outfit" then
		wearOutfit(model, template) -- your accessories instead of the block hair/blindfold
	else
		addLook(model, info)
	end
	return model
end

local function spawnNPC(info)
	local model = makeNPCModel(info)
	local _, kind = findCustomModel(info.Name)
	print(("[NPC] %s is using %s"):format(info.Name, kind == "Rig" and "your rig" or kind == "Outfit" and "your outfit" or "the built-in look"))
	if not model then
		return
	end
	model.Name = info.Name
	local humanoid = model:FindFirstChildWhichIsA("Humanoid", true)
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.MaxHealth = 1e6
		humanoid.Health = 1e6
	end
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

	-- Name tag and prompt go on the head (or any part if the model has no Head)
	local head = model:FindFirstChild("Head", true)
		or model:FindFirstChild("HumanoidRootPart", true)
		or model.PrimaryPart
		or model:FindFirstChildWhichIsA("BasePart", true)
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
	roleLabel.Text = info.Title and ("[ " .. string.upper(info.Title) .. " ]")
		or (info.Role == "Shop" and "[ SHOP ]" or "[ ! QUESTS ]")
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
	prompt.Parent = model:FindFirstChild("HumanoidRootPart", true) or head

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
