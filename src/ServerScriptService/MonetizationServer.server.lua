-- MonetizationServer (Script, ServerScriptService)
-- Game passes and Robux products. IDs live in MonetizationConfig.
-- NOTE: this must be the ONLY script in the game that sets MarketplaceService.ProcessReceipt.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local Monetization = require(ReplicatedStorage:WaitForChild("MonetizationConfig"))

local MAX_RECEIPTS_KEPT = 100

local productsById = {}
for _, product in Monetization.DevProducts do
	if product.Id and product.Id ~= 0 then
		productsById[product.Id] = product
	end
end

local passesById = {}
for _, pass in Monetization.GamePasses do
	if pass.Id and pass.Id ~= 0 then
		passesById[pass.Id] = pass
	end
end

---------------------------------------------------------------------
-- GAME PASSES (shown as player attributes like "Pass_DoubleXP")
---------------------------------------------------------------------
local function givePass(player, pass)
	if player:GetAttribute("Pass_" .. pass.Key) then
		return
	end
	player:SetAttribute("Pass_" .. pass.Key, true)
	if pass.Key == "VIP" then
		player:SetAttribute("VIP", true)
	end
end

local function checkPasses(player)
	for id, pass in passesById do
		local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
		if ok and owns then
			givePass(player, pass)
		end
	end
end

Players.PlayerAdded:Connect(checkPasses)
for _, player in Players:GetPlayers() do
	task.spawn(checkPasses, player)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	local pass = passesById[passId]
	if purchased and pass then
		givePass(player, pass)
		PlayerData.Notify(player, "Thanks for buying " .. pass.Name .. "!", Color3.fromRGB(120, 255, 160), "Purchase")
	end
end)

---------------------------------------------------------------------
-- DEVELOPER PRODUCTS
---------------------------------------------------------------------
MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox will try again next time they join
	end
	local data = PlayerData.WaitFor(player, 20)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local receiptId = tostring(receipt.PurchaseId)
	if data.Receipts[receiptId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- already given
	end

	local product = productsById[receipt.ProductId]
	if not product then
		warn("[Store] Unknown product ID " .. tostring(receipt.ProductId) .. ", add it to MonetizationConfig")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local parts = PlayerData.GrantRewards(player, product.Rewards)
	data.Receipts[receiptId] = os.time()

	-- Forget the oldest receipts so the save doesn't grow forever
	local count, oldestId, oldestTime = 0, nil, math.huge
	for id, time in data.Receipts do
		count += 1
		if type(time) == "number" and time < oldestTime then
			oldestId, oldestTime = id, time
		end
	end
	if count > MAX_RECEIPTS_KEPT and oldestId then
		data.Receipts[oldestId] = nil
	end
	PlayerData.MarkChanged(player, "Receipts")

	-- Only confirm once the purchase is safely saved
	if not PlayerData.SaveNow(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	PlayerData.Notify(
		player,
		"Purchase complete: " .. table.concat(parts, ", "),
		Color3.fromRGB(120, 255, 160),
		"Purchase"
	)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
