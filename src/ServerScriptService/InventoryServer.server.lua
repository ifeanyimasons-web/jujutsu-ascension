-- InventoryServer (Script, ServerScriptService)
-- Using items, equipping cursed tools, and the shop (buy / sell). Items live in ItemConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local Remotes = require(ServerScriptService:WaitForChild("Remotes"))
local ItemConfig = require(ReplicatedStorage:WaitForChild("ItemConfig"))

local MAX_BUY = 50

local useCooldowns = {} -- [Player] = { [itemName] = os.clock() }

local function fail(message)
	return { Ok = false, Message = message }
end

local function validAmount(amount)
	if type(amount) ~= "number" or amount ~= amount then
		return 1
	end
	return math.clamp(math.floor(amount), 1, MAX_BUY)
end

---------------------------------------------------------------------
-- TOOL MODELS ON THE CHARACTER
---------------------------------------------------------------------
local function attachToolModel(player)
	local character = player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("EquippedCursedTool")
	if old then
		old:Destroy()
	end
	local data = PlayerData.Get(player)
	local toolName = data and data.EquippedTool
	local models = ReplicatedStorage:FindFirstChild("ToolModels")
	local template = toolName and models and models:FindFirstChild(toolName)
	local arm = character:FindFirstChild("Right Arm") or character:FindFirstChild("RightHand")
	if not template or not arm then
		return
	end
	local model = template:Clone()
	model.Name = "EquippedCursedTool"
	local handle = model:FindFirstChild("Handle", true) or model:FindFirstChildWhichIsA("BasePart", true)
	if not handle then
		warn("[Inventory] ToolModels." .. toolName .. " needs a Part named Handle")
		model:Destroy()
		return
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.Massless = true
		end
	end
	if model:IsA("Model") then
		model.PrimaryPart = handle
	end
	-- Hold it in the hand (bottom of the arm)
	local gripCFrame = arm.CFrame * CFrame.new(0, -arm.Size.Y / 2, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	if model:IsA("Model") then
		model:PivotTo(gripCFrame)
	else
		handle.CFrame = gripCFrame
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = arm
	weld.Part1 = handle
	weld.Parent = handle
	model.Parent = character
end

---------------------------------------------------------------------
-- USE
---------------------------------------------------------------------
Remotes.On("UseItem", function(player, itemName)
	local item = ItemConfig.GetItem(itemName)
	local data = PlayerData.Get(player)
	if not item or not data then
		return fail("Unknown item")
	end
	if item.Type ~= "Consumable" then
		return fail("You can't use that, equip it instead")
	end
	if PlayerData.CountItem(player, itemName) <= 0 then
		return fail("You don't have any")
	end
	useCooldowns[player] = useCooldowns[player] or {}
	local readyAt = useCooldowns[player][itemName] or 0
	if os.clock() < readyAt then
		return fail(("Wait %d seconds"):format(math.ceil(readyAt - os.clock())))
	end

	local effect = item.Effect or {}
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if (effect.Heal or effect.RestoreCE) and (not humanoid or humanoid.Health <= 0) then
		return fail("You need to be alive")
	end
	if effect.Heal and humanoid.Health >= humanoid.MaxHealth then
		return fail("You're already at full health")
	end

	if not PlayerData.AddItem(player, itemName, -1) then
		return fail("You don't have any")
	end
	useCooldowns[player][itemName] = os.clock() + (item.UseCooldown or 1)

	local message = "Used " .. itemName
	if effect.Heal then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * effect.Heal)
	end
	if effect.RestoreCE then
		local maxCE = character:GetAttribute("MaxCE") or 0
		character:SetAttribute("CE", math.min(maxCE, (character:GetAttribute("CE") or 0) + maxCE * effect.RestoreCE))
	end
	if effect.Boost then
		local now = os.time()
		local current = math.max(data.Boosts[effect.Boost] or 0, now)
		data.Boosts[effect.Boost] = current + (effect.Minutes or 15) * 60
		PlayerData.MarkChanged(player, "Boosts")
		message = ("2x %s for %d more minutes"):format(effect.Boost, math.ceil((data.Boosts[effect.Boost] - now) / 60))
	end
	if effect.ClanSpins or effect.CTSpins then
		local parts = PlayerData.GrantRewards(player, { ClanSpins = effect.ClanSpins, CTSpins = effect.CTSpins })
		message = table.concat(parts, ", ")
	end
	PlayerData.FireEvent(player, "UseItem", itemName)
	return { Ok = true, Message = message }
end)

---------------------------------------------------------------------
-- EQUIP
---------------------------------------------------------------------
Remotes.On("EquipItem", function(player, itemName)
	local data = PlayerData.Get(player)
	if not data then
		return fail("Still loading")
	end
	if itemName == nil or data.EquippedTool == itemName then
		data.EquippedTool = nil
		PlayerData.MarkChanged(player, "EquippedTool")
		attachToolModel(player)
		return { Ok = true, Message = "Unequipped" }
	end
	local item = ItemConfig.GetItem(itemName)
	if not item or item.Type ~= "Tool" then
		return fail("You can only equip cursed tools")
	end
	if PlayerData.CountItem(player, itemName) <= 0 then
		return fail("You don't have that")
	end
	data.EquippedTool = itemName
	PlayerData.MarkChanged(player, "EquippedTool")
	attachToolModel(player)
	return { Ok = true, Message = "Equipped " .. itemName }
end)

---------------------------------------------------------------------
-- SHOP
---------------------------------------------------------------------
Remotes.On("BuyItem", function(player, itemName, amount)
	local item = ItemConfig.GetItem(itemName)
	if not item or not item.Price then
		return fail("That isn't for sale")
	end
	amount = validAmount(amount)
	if item.Type == "Tool" then
		amount = 1
		if PlayerData.CountItem(player, itemName) > 0 then
			return fail("You already own this")
		end
	end
	local cost = item.Price * amount
	if not PlayerData.AddYen(player, -cost) then
		return fail(("Not enough Yen (need %d)"):format(cost))
	end
	PlayerData.AddItem(player, itemName, amount)
	return { Ok = true, Message = ("Bought %dx %s"):format(amount, itemName) }
end)

Remotes.On("SellItem", function(player, itemName, amount)
	local item = ItemConfig.GetItem(itemName)
	if not item then
		return fail("Unknown item")
	end
	amount = validAmount(amount)
	local data = PlayerData.Get(player)
	if data and data.EquippedTool == itemName and PlayerData.CountItem(player, itemName) <= amount then
		return fail("Unequip it first")
	end
	if not PlayerData.AddItem(player, itemName, -amount) then
		return fail("You don't have that many")
	end
	local yen = ItemConfig.SellPrice(itemName) * amount
	PlayerData.AddYen(player, yen)
	return { Ok = true, Message = ("Sold %dx %s for %d Yen"):format(amount, itemName, yen) }
end)

---------------------------------------------------------------------
-- PLAYERS
---------------------------------------------------------------------
local function onPlayerAdded(player)
	player.CharacterAppearanceLoaded:Connect(function()
		attachToolModel(player)
	end)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.5)
		attachToolModel(player)
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerRemoving:Connect(function(player)
	useCooldowns[player] = nil
end)
