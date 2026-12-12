-- GameUI (LocalScript, StarterPlayer > StarterPlayerScripts)
-- Side menu + windows: Inventory, Shop, Quests, Daily, Store, Trade, Settings.
-- Also: quest tracker, raid banner, background music, VIP chat tag, NPC prompts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ItemConfig = require(ReplicatedStorage:WaitForChild("ItemConfig"))
local QuestConfig = require(ReplicatedStorage:WaitForChild("QuestConfig"))
local DailyConfig = require(ReplicatedStorage:WaitForChild("DailyConfig"))
local Monetization = require(ReplicatedStorage:WaitForChild("MonetizationConfig"))
local SoundConfig = require(ReplicatedStorage:WaitForChild("SoundConfig"))
local SoundPlayer = require(ReplicatedStorage:WaitForChild("SoundPlayer"))

local remotes = ReplicatedStorage:WaitForChild("GameRemotes", 30)
local requestRemote = remotes and remotes:WaitForChild("Request", 30)
local pushRemote = remotes and remotes:WaitForChild("Push", 30)
if not requestRemote or not pushRemote then
	warn("[GameUI] GameRemotes.Request is missing: is StateServer running?")
	return
end

---------------------------------------------------------------------
-- THEME + UI HELPERS
---------------------------------------------------------------------
local BG = Color3.fromRGB(14, 10, 22)
local PANEL = Color3.fromRGB(24, 18, 38)
local ROW = Color3.fromRGB(34, 26, 52)
local ACCENT = Color3.fromRGB(140, 60, 255)
local GOLD = Color3.fromRGB(255, 215, 90)
local GREEN = Color3.fromRGB(90, 220, 140)
local RED = Color3.fromRGB(235, 80, 95)
local GRAY = Color3.fromRGB(150, 145, 165)
local WHITE = Color3.new(1, 1, 1)

local function create(className, props)
	local inst = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			inst[key] = value
		end
	end
	inst.Parent = props.Parent
	return inst
end

local function corner(parent, radius)
	return create("UICorner", { CornerRadius = UDim.new(0, radius or 6), Parent = parent })
end

local function label(parent, text, props)
	local l = create("TextLabel", {
		BackgroundTransparency = 1,
		Font = props and props.Font or Enum.Font.GothamBold,
		TextSize = props and props.TextSize or 15,
		TextColor3 = props and props.Color or WHITE,
		TextXAlignment = props and props.XAlign or Enum.TextXAlignment.Left,
		TextWrapped = true,
		Text = text,
		Size = props and props.Size or UDim2.new(1, 0, 0, 20),
		Position = props and props.Position or UDim2.new(),
		LayoutOrder = props and props.Order or 0,
		Parent = parent,
	})
	return l
end

local function button(parent, text, color, size, onClick, props)
	local b = create("TextButton", {
		Size = size,
		Position = props and props.Position or UDim2.new(),
		AnchorPoint = props and props.Anchor or Vector2.zero,
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Font = Enum.Font.GothamBlack,
		TextSize = props and props.TextSize or 14,
		TextColor3 = WHITE,
		Text = text,
		LayoutOrder = props and props.Order or 0,
		Parent = parent,
	})
	corner(b, 6)
	b.Activated:Connect(function()
		SoundPlayer.Play("Click")
		onClick()
	end)
	return b
end

local function clear(frame)
	for _, child in frame:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function scrolling(parent, size, position)
	local frame = create("ScrollingFrame", {
		Size = size,
		Position = position or UDim2.new(),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = ACCENT,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = parent,
	})
	create("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, Parent = frame })
	create("UIPadding", { PaddingRight = UDim.new(0, 8), Parent = frame })
	return frame
end

local function rowFrame(parent, height, order)
	local row = create("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = ROW,
		LayoutOrder = order or 0,
		Parent = parent,
	})
	corner(row, 6)
	return row
end

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	local h, m, s = seconds // 3600, (seconds % 3600) // 60, seconds % 60
	if h > 0 then
		return ("%d:%02d:%02d"):format(h, m, s)
	end
	return ("%d:%02d"):format(m, s)
end

local function rarityColor(item)
	return item and ItemConfig.RarityColors[item.Rarity] or WHITE
end

local function rewardsText(rewards)
	local parts = {}
	if not rewards then
		return ""
	end
	if rewards.Yen then
		table.insert(parts, rewards.Yen .. " Yen")
	end
	if rewards.XP then
		table.insert(parts, rewards.XP .. " XP")
	end
	if rewards.ClanSpins then
		table.insert(parts, rewards.ClanSpins .. " Clan Spin" .. (rewards.ClanSpins == 1 and "" or "s"))
	end
	if rewards.CTSpins then
		table.insert(parts, rewards.CTSpins .. " CT Spin" .. (rewards.CTSpins == 1 and "" or "s"))
	end
	for name, amount in rewards.Items or {} do
		table.insert(parts, name .. " x" .. amount)
	end
	return table.concat(parts, ", ")
end

---------------------------------------------------------------------
-- STATE FROM THE SERVER
---------------------------------------------------------------------
local state = nil
local timeOffset = 0 -- server os.time() minus ours
local tradeState = nil
local refreshers = {} -- functions run when state changes

local function serverTime()
	return os.time() + timeOffset
end

local status -- set below (the message line at the bottom of the window)

local function request(action, ...)
	local ok, result = pcall(requestRemote.InvokeServer, requestRemote, action, ...)
	if not ok then
		result = { Ok = false, Message = "Couldn't reach the server" }
	end
	if type(result) == "table" and result.Message and status then
		status.Text = result.Message
		status.TextColor3 = result.Ok and GREEN or RED
		if not result.Ok then
			SoundPlayer.Play("Error")
		end
	end
	return result
end

local function applySettings()
	local settings = state and state.Settings or {}
	player:SetAttribute("Setting_MusicVolume", settings.MusicVolume or 0.5)
	player:SetAttribute("Setting_SFXVolume", settings.SFXVolume or 0.7)
	player:SetAttribute("Setting_DamageNumbers", settings.DamageNumbers ~= false)
	player:SetAttribute("Setting_Effects", settings.Effects ~= false)
end

local function setState(newState)
	if type(newState) ~= "table" then
		return
	end
	state = newState
	timeOffset = (newState.ServerTime or os.time()) - os.time()
	applySettings()
	for _, refresh in refreshers do
		task.spawn(refresh)
	end
end

---------------------------------------------------------------------
-- SCREEN
---------------------------------------------------------------------
local gui = create("ScreenGui", {
	Name = "GameUI",
	ResetOnSpawn = false,
	DisplayOrder = 20,
	Enabled = false,
	Parent = playerGui,
})

-- Side menu
local sidebar = create("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 16, 0.5, 20),
	Size = UDim2.fromOffset(130, 7 * 42),
	BackgroundTransparency = 1,
	Parent = gui,
})
create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = sidebar })

-- Window
local window = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(640, 460),
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.05,
	Visible = false,
	Parent = gui,
})
corner(window, 10)
create("UIStroke", { Color = ACCENT, Thickness = 2, Transparency = 0.3, Parent = window })
create("UISizeConstraint", { MaxSize = Vector2.new(640, 460), Parent = window })
local windowScale = create("UIScale", { Parent = window })

local windowTitle = label(window, "", {
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	Position = UDim2.fromOffset(18, 10),
	Size = UDim2.new(1, -80, 0, 34),
})
button(window, "X", RED, UDim2.fromOffset(34, 34), function()
	window.Visible = false
end, { Position = UDim2.new(1, -46, 0, 10), TextSize = 18 })

local content = create("Frame", {
	Position = UDim2.fromOffset(18, 52),
	Size = UDim2.new(1, -36, 1, -88),
	BackgroundTransparency = 1,
	Parent = window,
})
status = label(window, "", {
	Position = UDim2.new(0, 18, 1, -30),
	Size = UDim2.new(1, -36, 0, 22),
	Color = GRAY,
	TextSize = 14,
})

-- Smaller screens (phones): shrink the window
local function updateScale()
	local camera = workspace.CurrentCamera
	if camera then
		local size = camera.ViewportSize
		windowScale.Scale = math.min(1, (size.X - 40) / 640, (size.Y - 40) / 460)
	end
end
updateScale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end

local panels = {} -- [name] = { Frame, Refresh, Title }
local currentPanel = nil

local function openPanel(name, arg)
	local panel = panels[name]
	if not panel then
		return
	end
	if window.Visible and currentPanel == name and arg == nil then
		window.Visible = false -- clicking the same button again closes it
		return
	end
	for otherName, other in panels do
		other.Frame.Visible = otherName == name
	end
	currentPanel = name
	windowTitle.Text = panel.Title
	status.Text = ""
	panel.Arg = arg
	window.Visible = true
	panel.Refresh()
end

local function addPanel(name, title, color, order)
	local frame = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = content,
	})
	local panel = { Frame = frame, Title = title, Refresh = function() end }
	panels[name] = panel
	local b = button(sidebar, string.upper(name), PANEL, UDim2.new(1, 0, 0, 36), function()
		openPanel(name)
	end, { Order = order, TextSize = 14 })
	create("UIStroke", { Color = color, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b })
	panel.Button = b
	table.insert(refreshers, function()
		if window.Visible and currentPanel == name then
			panel.Refresh()
		end
	end)
	return panel
end

---------------------------------------------------------------------
-- INVENTORY
---------------------------------------------------------------------
do
	local panel = addPanel("Inventory", "INVENTORY", GOLD, 1)
	local boostsLabel = label(panel.Frame, "", { Color = GOLD, TextSize = 14 })
	local list = scrolling(panel.Frame, UDim2.new(0.56, 0, 1, -28), UDim2.fromOffset(0, 26))
	local detail = create("Frame", {
		Position = UDim2.new(0.58, 0, 0, 26),
		Size = UDim2.new(0.42, 0, 1, -28),
		BackgroundColor3 = PANEL,
		Parent = panel.Frame,
	})
	corner(detail, 8)
	create("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 12),
		Parent = detail,
	})
	local selected = nil

	local function refreshDetail()
		clear(detail)
		local item = ItemConfig.GetItem(selected)
		local count = state and state.Inventory[selected] or 0
		if not item or count <= 0 then
			label(detail, "Select an item", { Color = GRAY })
			return
		end
		label(detail, selected, { Font = Enum.Font.GothamBlack, TextSize = 20, Color = rarityColor(item), Size = UDim2.new(1, 0, 0, 50) })
		label(detail, item.Rarity .. "  ·  " .. item.Type, { Color = GRAY, TextSize = 13, Position = UDim2.fromOffset(0, 50) })
		label(detail, item.Description or "", {
			Font = Enum.Font.Gotham,
			TextSize = 14,
			Position = UDim2.fromOffset(0, 74),
			Size = UDim2.new(1, 0, 0, 60),
		})
		label(detail, "You have: " .. count, { Position = UDim2.fromOffset(0, 136) })

		local y = 170
		if item.Type == "Consumable" then
			button(detail, "USE", GREEN, UDim2.new(1, 0, 0, 36), function()
				request("UseItem", selected)
			end, { Position = UDim2.fromOffset(0, y) })
		else
			local equipped = state.EquippedTool == selected
			button(detail, equipped and "UNEQUIP" or "EQUIP", equipped and GRAY or ACCENT, UDim2.new(1, 0, 0, 36), function()
				request("EquipItem", selected)
			end, { Position = UDim2.fromOffset(0, y) })
		end
		button(
			detail,
			("SELL 1  (+%d Yen)"):format(ItemConfig.SellPrice(selected)),
			RED,
			UDim2.new(1, 0, 0, 32),
			function()
				request("SellItem", selected, 1)
			end,
			{ Position = UDim2.fromOffset(0, y + 44), TextSize = 13 }
		)
	end

	panel.Refresh = function()
		clear(list)
		if not state then
			label(list, "Loading...", { Color = GRAY })
			return
		end
		-- Boost timers
		local boosts = {}
		for name, ends in state.Boosts or {} do
			local left = ends - serverTime()
			if left > 0 then
				table.insert(boosts, ("2x %s: %s"):format(name, formatTime(left)))
			end
		end
		boostsLabel.Text = #boosts > 0 and table.concat(boosts, "     ") or ""

		local names = {}
		for name in state.Inventory do
			if ItemConfig.GetItem(name) then
				table.insert(names, name)
			end
		end
		table.sort(names)
		if #names == 0 then
			label(list, "Your inventory is empty. Buy items in the SHOP or get drops from curses.", {
				Color = GRAY,
				Size = UDim2.new(1, 0, 0, 44),
			})
		end
		for i, name in names do
			local item = ItemConfig.GetItem(name)
			local row = rowFrame(list, 38, i)
			local nameLabel = label(row, name, {
				Color = rarityColor(item),
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -110, 1, 0),
			})
			nameLabel.TextWrapped = false
			nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
			label(row, (state.EquippedTool == name and "EQUIPPED  " or "") .. "x" .. state.Inventory[name], {
				Color = state.EquippedTool == name and GREEN or GRAY,
				XAlign = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -110, 0, 0),
				Size = UDim2.new(0, 100, 1, 0),
				TextSize = 13,
			})
			local click = create("TextButton", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = "",
				Parent = row,
			})
			click.Activated:Connect(function()
				selected = name
				SoundPlayer.Play("Click")
				refreshDetail()
			end)
			if selected == name then
				create("UIStroke", { Color = GOLD, Thickness = 1.5, Parent = row })
			end
		end
		refreshDetail()
	end
end

---------------------------------------------------------------------
-- SHOP
---------------------------------------------------------------------
do
	local panel = addPanel("Shop", "SHOP", GREEN, 2)
	local yenLabel = label(panel.Frame, "", { Color = GREEN, TextSize = 16 })
	local list = scrolling(panel.Frame, UDim2.new(1, 0, 1, -28), UDim2.fromOffset(0, 28))

	panel.Refresh = function()
		yenLabel.Text = "Your Yen: " .. tostring(player:GetAttribute("Yen") or 0)
		clear(list)
		for i, name in ItemConfig.ShopOrder do
			local item = ItemConfig.GetItem(name)
			if item and item.Price then
				local row = rowFrame(list, 58, i)
				label(row, name, {
					Color = rarityColor(item),
					Font = Enum.Font.GothamBlack,
					Position = UDim2.fromOffset(12, 6),
					Size = UDim2.new(1, -250, 0, 20),
				})
				label(row, item.Description or "", {
					Font = Enum.Font.Gotham,
					TextSize = 13,
					Color = GRAY,
					Position = UDim2.fromOffset(12, 28),
					Size = UDim2.new(1, -250, 0, 24),
				})
				label(row, item.Price .. " Yen", {
					Color = GOLD,
					XAlign = Enum.TextXAlignment.Right,
					Position = UDim2.new(1, -240, 0, 0),
					Size = UDim2.new(0, 80, 1, 0),
				})
				local owned = item.Type == "Tool" and state and (state.Inventory[name] or 0) > 0
				if owned then
					label(row, "OWNED", {
						Color = GREEN,
						XAlign = Enum.TextXAlignment.Center,
						Position = UDim2.new(1, -150, 0, 0),
						Size = UDim2.new(0, 140, 1, 0),
					})
				else
					button(row, "BUY", GREEN, UDim2.fromOffset(64, 36), function()
						local result = request("BuyItem", name, 1)
						if type(result) == "table" and result.Ok then
							SoundPlayer.Play("Purchase")
						end
					end, { Position = UDim2.new(1, -150, 0.5, -18) })
					if item.Type == "Consumable" then
						button(row, "x5", ACCENT, UDim2.fromOffset(64, 36), function()
							local result = request("BuyItem", name, 5)
							if type(result) == "table" and result.Ok then
								SoundPlayer.Play("Purchase")
							end
						end, { Position = UDim2.new(1, -78, 0.5, -18) })
					end
				end
			end
		end
	end
	player:GetAttributeChangedSignal("Yen"):Connect(function()
		if window.Visible and currentPanel == "Shop" then
			yenLabel.Text = "Your Yen: " .. tostring(player:GetAttribute("Yen") or 0)
		end
	end)
end

---------------------------------------------------------------------
-- QUESTS
---------------------------------------------------------------------
local function questGivers()
	local result = {}
	for _, npc in QuestConfig.NPCs do
		if npc.Role == "Quests" then
			table.insert(result, npc)
		end
	end
	return result
end

do
	local panel = addPanel("Quests", "QUESTS", Color3.fromRGB(255, 160, 60), 3)
	local list = scrolling(panel.Frame, UDim2.fromScale(1, 1))

	panel.Refresh = function()
		clear(list)
		if not state then
			return
		end
		local order = 0
		local function nextOrder()
			order += 1
			return order
		end
		local level = player:GetAttribute("Level") or 1

		-- Active
		local active = 0
		for _ in state.Quests do
			active += 1
		end
		label(list, ("ACTIVE QUESTS  (%d/%d)"):format(active, QuestConfig.MaxActiveQuests), {
			Font = Enum.Font.GothamBlack,
			Color = GOLD,
			Order = nextOrder(),
		})
		if active == 0 then
			label(list, "No active quests. Take one below or talk to a quest NPC.", { Color = GRAY, Order = nextOrder() })
		end
		for questId, progress in state.Quests do
			local quest = QuestConfig.Quests[questId]
			if quest then
				local row = rowFrame(list, 62, nextOrder())
				label(row, quest.Name, { Font = Enum.Font.GothamBlack, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -130, 0, 20) })
				label(row, quest.Description, {
					Font = Enum.Font.Gotham,
					TextSize = 13,
					Color = GRAY,
					Position = UDim2.fromOffset(12, 26),
					Size = UDim2.new(1, -130, 0, 16),
				})
				local barBack = create("Frame", {
					Position = UDim2.fromOffset(12, 46),
					Size = UDim2.new(1, -130, 0, 8),
					BackgroundColor3 = BG,
					Parent = row,
				})
				corner(barBack, 4)
				local fill = create("Frame", {
					Size = UDim2.fromScale(math.clamp(progress / quest.Amount, 0, 1), 1),
					BackgroundColor3 = GOLD,
					Parent = barBack,
				})
				corner(fill, 4)
				label(row, ("%d / %d"):format(math.min(progress, quest.Amount), quest.Amount), {
					XAlign = Enum.TextXAlignment.Right,
					Color = GOLD,
					Position = UDim2.new(1, -118, 0, 6),
					Size = UDim2.new(0, 106, 0, 20),
				})
				button(row, "ABANDON", RED, UDim2.fromOffset(106, 26), function()
					request("AbandonQuest", questId)
				end, { Position = UDim2.new(1, -118, 0, 30), TextSize = 12 })
			end
		end

		-- Available (from the NPC you talked to, or all quest NPCs)
		local givers = questGivers()
		if panel.Arg then
			for _, npc in QuestConfig.NPCs do
				if npc.Name == panel.Arg then
					givers = { npc }
				end
			end
		end
		for _, npc in givers do
			label(list, string.upper(npc.Name), {
				Font = Enum.Font.GothamBlack,
				Color = Color3.fromRGB(255, 160, 60),
				Order = nextOrder(),
				Size = UDim2.new(1, 0, 0, 30),
			})
			for _, questId in npc.Quests or {} do
				local quest = QuestConfig.Quests[questId]
				if quest and state.Quests[questId] == nil then
					local row = rowFrame(list, 66, nextOrder())
					label(row, quest.Name, { Font = Enum.Font.GothamBlack, Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -130, 0, 20) })
					label(row, quest.Description, {
						Font = Enum.Font.Gotham,
						TextSize = 13,
						Color = GRAY,
						Position = UDim2.fromOffset(12, 25),
						Size = UDim2.new(1, -130, 0, 16),
					})
					label(row, "Rewards: " .. rewardsText(quest.Rewards), {
						TextSize = 12,
						Color = GREEN,
						Position = UDim2.fromOffset(12, 43),
						Size = UDim2.new(1, -130, 0, 16),
					})
					local cooldown = (state.QuestCooldowns[questId] or 0) - serverTime()
					local statusText = nil
					if not quest.Repeatable and state.CompletedQuests[questId] then
						statusText = "DONE"
					elseif cooldown > 0 then
						statusText = "Again in " .. formatTime(cooldown)
					elseif level < (quest.MinLevel or 1) then
						statusText = "Needs Lv " .. quest.MinLevel
					end
					if statusText then
						label(row, statusText, {
							XAlign = Enum.TextXAlignment.Center,
							Color = GRAY,
							TextSize = 13,
							Position = UDim2.new(1, -118, 0, 0),
							Size = UDim2.new(0, 106, 1, 0),
						})
					else
						button(row, "ACCEPT", GREEN, UDim2.fromOffset(106, 34), function()
							request("AcceptQuest", questId)
						end, { Position = UDim2.new(1, -118, 0.5, -17) })
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------
-- DAILY REWARDS
---------------------------------------------------------------------
local dailyPanel
do
	local panel = addPanel("Daily", "DAILY REWARDS", GOLD, 4)
	dailyPanel = panel
	local info = label(panel.Frame, "", { Color = GRAY, Size = UDim2.new(1, 0, 0, 24) })
	local grid = create("Frame", {
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 0, 250),
		BackgroundTransparency = 1,
		Parent = panel.Frame,
	})
	create("UIGridLayout", {
		CellSize = UDim2.new(0.25, -8, 0, 118),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	local claimButton = button(panel.Frame, "CLAIM", GREEN, UDim2.fromOffset(220, 46), function()
		local result = request("ClaimDaily")
		if type(result) == "table" and result.Ok then
			SoundPlayer.Play("Reward")
		end
	end, { Position = UDim2.new(0.5, 0, 1, -50), Anchor = Vector2.new(0.5, 0), TextSize = 20 })

	panel.Refresh = function()
		clear(grid)
		if not state then
			return
		end
		local daily = state.Daily
		local count = #DailyConfig.Rewards
		local streak = daily.StreakAlive and daily.Streak or 0
		local nextIndex = (streak % count) + 1
		local claimedToday = not daily.CanClaim
		local currentIndex = claimedToday and (((daily.Streak - 1) % count) + 1) or nextIndex

		for i, rewards in DailyConfig.Rewards do
			local card = create("Frame", { BackgroundColor3 = ROW, LayoutOrder = i, Parent = grid })
			corner(card, 8)
			local isCurrent = i == currentIndex
			local done = i < currentIndex or (claimedToday and isCurrent)
			if isCurrent then
				create("UIStroke", { Color = GOLD, Thickness = 2, Parent = card })
			end
			label(card, "DAY " .. i, {
				Font = Enum.Font.GothamBlack,
				XAlign = Enum.TextXAlignment.Center,
				Color = isCurrent and GOLD or WHITE,
				Position = UDim2.fromOffset(0, 8),
			})
			label(card, rewardsText(rewards), {
				Font = Enum.Font.Gotham,
				TextSize = 13,
				XAlign = Enum.TextXAlignment.Center,
				Color = GRAY,
				Position = UDim2.fromOffset(6, 32),
				Size = UDim2.new(1, -12, 0, 60),
			})
			if done then
				label(card, "CLAIMED", {
					XAlign = Enum.TextXAlignment.Center,
					Color = GREEN,
					TextSize = 13,
					Position = UDim2.new(0, 0, 1, -24),
				})
			end
		end
		if daily.CanClaim then
			info.Text = ("Day %d is ready to claim!"):format(nextIndex)
			claimButton.Text = "CLAIM"
			claimButton.BackgroundColor3 = GREEN
		else
			info.Text = ("Streak: %d day%s. Next reward in %s"):format(
				daily.Streak,
				daily.Streak == 1 and "" or "s",
				formatTime(daily.NextReset - serverTime())
			)
			claimButton.Text = "COME BACK TOMORROW"
			claimButton.BackgroundColor3 = GRAY
		end
		if player:GetAttribute("Pass_VIP") then
			info.Text ..= "   (VIP: 2x rewards)"
		end
	end
end

---------------------------------------------------------------------
-- STORE (Robux)
---------------------------------------------------------------------
do
	local panel = addPanel("Store", "STORE", Color3.fromRGB(120, 220, 255), 5)
	local list = scrolling(panel.Frame, UDim2.fromScale(1, 1))

	panel.Refresh = function()
		clear(list)
		local any = false
		local order = 0
		label(list, "GAME PASSES", { Font = Enum.Font.GothamBlack, Color = GOLD, Order = 0 })
		for _, pass in Monetization.GamePasses do
			if pass.Id and pass.Id ~= 0 then
				any = true
				order += 1
				local row = rowFrame(list, 56, order)
				label(row, pass.Name, { Font = Enum.Font.GothamBlack, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -140, 0, 20) })
				label(row, pass.Description, {
					Font = Enum.Font.Gotham,
					TextSize = 13,
					Color = GRAY,
					Position = UDim2.fromOffset(12, 28),
					Size = UDim2.new(1, -140, 0, 20),
				})
				if player:GetAttribute("Pass_" .. pass.Key) then
					label(row, "OWNED", {
						XAlign = Enum.TextXAlignment.Center,
						Color = GREEN,
						Position = UDim2.new(1, -120, 0, 0),
						Size = UDim2.new(0, 110, 1, 0),
					})
				else
					button(row, "BUY", Color3.fromRGB(0, 160, 90), UDim2.fromOffset(100, 36), function()
						MarketplaceService:PromptGamePassPurchase(player, pass.Id)
					end, { Position = UDim2.new(1, -112, 0.5, -18) })
				end
			end
		end
		order += 1
		label(list, "ROBUX PACKS", { Font = Enum.Font.GothamBlack, Color = GOLD, Order = order })
		for _, product in Monetization.DevProducts do
			if product.Id and product.Id ~= 0 then
				any = true
				order += 1
				local row = rowFrame(list, 46, order)
				label(row, product.Name, { Font = Enum.Font.GothamBlack, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -140, 1, 0) })
				button(row, "BUY", Color3.fromRGB(0, 160, 90), UDim2.fromOffset(100, 32), function()
					MarketplaceService:PromptProductPurchase(player, product.Id)
				end, { Position = UDim2.new(1, -112, 0.5, -16) })
			end
		end
		if not any then
			clear(list)
			label(list, "The store isn't open yet. (Add game pass / product IDs in MonetizationConfig.)", {
				Color = GRAY,
				Size = UDim2.new(1, 0, 0, 44),
			})
		end
	end
end

---------------------------------------------------------------------
-- TRADE
---------------------------------------------------------------------
local tradePanel
do
	local panel = addPanel("Trade", "TRADE", Color3.fromRGB(255, 120, 200), 6)
	tradePanel = panel
	local draft = { Items = {}, Yen = 0 }

	local function sendDraft()
		request("TradeSetOffer", draft)
	end

	local function offerList(parent, offer)
		local any = false
		if offer and offer.Yen and offer.Yen > 0 then
			any = true
			label(parent, offer.Yen .. " Yen", { Color = GOLD })
		end
		for name, amount in offer and offer.Items or {} do
			any = true
			label(parent, name .. "  x" .. amount, { Color = rarityColor(ItemConfig.GetItem(name)) })
		end
		if not any then
			label(parent, "(nothing yet)", { Color = GRAY })
		end
	end

	panel.Refresh = function()
		clear(panel.Frame)
		if not tradeState then
			-- Pick someone to trade with
			label(panel.Frame, "Pick a player to trade items and Yen with.", { Color = GRAY })
			local list = scrolling(panel.Frame, UDim2.new(1, 0, 1, -28), UDim2.fromOffset(0, 28))
			local order = 0
			for _, other in Players:GetPlayers() do
				if other ~= player then
					order += 1
					local row = rowFrame(list, 42, order)
					label(row, other.DisplayName .. "  (@" .. other.Name .. ")", {
						Position = UDim2.fromOffset(12, 0),
						Size = UDim2.new(1, -140, 1, 0),
					})
					button(row, "TRADE", ACCENT, UDim2.fromOffset(100, 30), function()
						request("TradeRequest", other.UserId)
					end, { Position = UDim2.new(1, -112, 0.5, -15) })
				end
			end
			if order == 0 then
				label(list, "Nobody else is in this server.", { Color = GRAY })
			end
			return
		end

		-- Trading view
		local half = UDim2.new(0.5, -6, 1, -60)
		local mine = create("Frame", { Size = half, BackgroundColor3 = PANEL, Parent = panel.Frame })
		corner(mine, 8)
		local theirs = create("Frame", {
			Position = UDim2.new(0.5, 6, 0, 0),
			Size = half,
			BackgroundColor3 = PANEL,
			Parent = panel.Frame,
		})
		corner(theirs, 8)

		label(mine, "YOUR OFFER" .. (tradeState.MyReady and "  (READY)" or ""), {
			Font = Enum.Font.GothamBlack,
			Color = tradeState.MyReady and GREEN or WHITE,
			Position = UDim2.fromOffset(10, 6),
		})
		label(theirs, string.upper(tradeState.Partner) .. (tradeState.TheirReady and "  (READY)" or ""), {
			Font = Enum.Font.GothamBlack,
			Color = tradeState.TheirReady and GREEN or WHITE,
			Position = UDim2.fromOffset(10, 6),
		})

		-- Their offer
		local theirList = scrolling(theirs, UDim2.new(1, -20, 1, -40), UDim2.fromOffset(10, 34))
		offerList(theirList, tradeState.TheirOffer)

		-- My offer: Yen box + my tradeable items with - / +
		draft = {
			Items = table.clone(tradeState.MyOffer and tradeState.MyOffer.Items or {}),
			Yen = tradeState.MyOffer and tradeState.MyOffer.Yen or 0,
		}
		local yenBox = create("TextBox", {
			Position = UDim2.fromOffset(10, 32),
			Size = UDim2.new(1, -20, 0, 28),
			BackgroundColor3 = ROW,
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			TextColor3 = GOLD,
			PlaceholderText = "Yen to offer",
			Text = draft.Yen > 0 and tostring(draft.Yen) or "",
			ClearTextOnFocus = false,
			Parent = mine,
		})
		corner(yenBox, 6)
		yenBox.FocusLost:Connect(function()
			draft.Yen = math.max(0, math.floor(tonumber(yenBox.Text) or 0))
			sendDraft()
		end)

		local myList = scrolling(mine, UDim2.new(1, -20, 1, -72), UDim2.fromOffset(10, 66))
		local order = 0
		for name, have in state and state.Inventory or {} do
			local item = ItemConfig.GetItem(name)
			if item and item.Tradeable ~= false then
				order += 1
				local row = rowFrame(myList, 32, order)
				local offered = draft.Items[name] or 0
				local nameLabel = label(row, ("%s  %d/%d"):format(name, offered, have), {
					TextSize = 13,
					Color = rarityColor(item),
					Position = UDim2.fromOffset(8, 0),
					Size = UDim2.new(1, -72, 1, 0),
				})
				nameLabel.TextWrapped = false
				nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
				button(row, "-", RED, UDim2.fromOffset(26, 24), function()
					draft.Items[name] = math.max(0, (draft.Items[name] or 0) - 1)
					if draft.Items[name] == 0 then
						draft.Items[name] = nil
					end
					sendDraft()
				end, { Position = UDim2.new(1, -60, 0.5, -12) })
				button(row, "+", GREEN, UDim2.fromOffset(26, 24), function()
					draft.Items[name] = math.min(have, (draft.Items[name] or 0) + 1)
					sendDraft()
				end, { Position = UDim2.new(1, -30, 0.5, -12) })
			end
		end
		if order == 0 then
			label(myList, "No tradeable items.", { Color = GRAY })
		end

		local readyButton = button(
			panel.Frame,
			tradeState.MyReady and "UNREADY" or "READY",
			tradeState.MyReady and GRAY or GREEN,
			UDim2.fromOffset(180, 40),
			function()
				request("TradeReady", not tradeState.MyReady)
			end,
			{ Position = UDim2.new(0.5, -186, 1, -46) }
		)
		readyButton.TextSize = 16
		button(panel.Frame, "CANCEL", RED, UDim2.fromOffset(180, 40), function()
			request("TradeCancel")
		end, { Position = UDim2.new(0.5, 6, 1, -46), TextSize = 16 })
		if tradeState.Countdown then
			status.Text = ("Both ready! Trading in %d..."):format(math.ceil(tradeState.Countdown))
			status.TextColor3 = GREEN
		end
	end
end

-- Trade invite popup
local invitePopup = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 120),
	Size = UDim2.fromOffset(360, 96),
	BackgroundColor3 = BG,
	Visible = false,
	Parent = gui,
})
corner(invitePopup, 10)
create("UIStroke", { Color = Color3.fromRGB(255, 120, 200), Thickness = 2, Parent = invitePopup })
local inviteText = label(invitePopup, "", {
	XAlign = Enum.TextXAlignment.Center,
	Position = UDim2.fromOffset(10, 10),
	Size = UDim2.new(1, -20, 0, 36),
})
local inviteFrom = nil
button(invitePopup, "ACCEPT", GREEN, UDim2.fromOffset(150, 34), function()
	invitePopup.Visible = false
	if inviteFrom then
		request("TradeAccept", inviteFrom)
	end
end, { Position = UDim2.new(0.5, -156, 1, -44) })
button(invitePopup, "DECLINE", RED, UDim2.fromOffset(150, 34), function()
	invitePopup.Visible = false
	request("TradeDecline")
end, { Position = UDim2.new(0.5, 6, 1, -44) })

---------------------------------------------------------------------
-- SETTINGS
---------------------------------------------------------------------
do
	local panel = addPanel("Settings", "SETTINGS", GRAY, 7)
	create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = panel.Frame })
	local saveQueued = false

	local function current()
		local settings = {
			MusicVolume = player:GetAttribute("Setting_MusicVolume") or 0.5,
			SFXVolume = player:GetAttribute("Setting_SFXVolume") or 0.7,
			DamageNumbers = player:GetAttribute("Setting_DamageNumbers") ~= false,
			Effects = player:GetAttribute("Setting_Effects") ~= false,
		}
		return settings
	end

	local function save(settings)
		for key, value in settings do
			player:SetAttribute("Setting_" .. key, value)
		end
		if state then
			state.Settings = settings
		end
		if not saveQueued then
			saveQueued = true
			task.delay(1, function()
				saveQueued = false
				request("SaveSettings", current())
				status.Text = "Settings saved"
				status.TextColor3 = GREEN
			end)
		end
		panel.Refresh()
	end

	panel.Refresh = function()
		clear(panel.Frame)
		local settings = current()

		local function volumeRow(order, title, key)
			local row = rowFrame(panel.Frame, 46, order)
			label(row, title, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.5, 0, 1, 0) })
			label(row, math.floor(settings[key] * 100 + 0.5) .. "%", {
				XAlign = Enum.TextXAlignment.Center,
				Position = UDim2.new(1, -150, 0, 0),
				Size = UDim2.new(0, 70, 1, 0),
				Color = GOLD,
			})
			button(row, "-", RED, UDim2.fromOffset(34, 32), function()
				settings[key] = math.max(0, settings[key] - 0.1)
				save(settings)
			end, { Position = UDim2.new(1, -190, 0.5, -16) })
			button(row, "+", GREEN, UDim2.fromOffset(34, 32), function()
				settings[key] = math.min(1, settings[key] + 0.1)
				save(settings)
			end, { Position = UDim2.new(1, -76, 0.5, -16) })
		end

		local function toggleRow(order, title, key)
			local row = rowFrame(panel.Frame, 46, order)
			label(row, title, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.6, 0, 1, 0) })
			button(row, settings[key] and "ON" or "OFF", settings[key] and GREEN or GRAY, UDim2.fromOffset(110, 32), function()
				settings[key] = not settings[key]
				save(settings)
			end, { Position = UDim2.new(1, -124, 0.5, -16) })
		end

		volumeRow(1, "Music volume", "MusicVolume")
		volumeRow(2, "Sound effects volume", "SFXVolume")
		toggleRow(3, "Damage numbers", "DamageNumbers")
		toggleRow(4, "Hit effects (turn off for more FPS)", "Effects")
	end
end

---------------------------------------------------------------------
-- QUEST TRACKER (right side)
---------------------------------------------------------------------
local tracker = create("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 60),
	Size = UDim2.fromOffset(250, 200),
	BackgroundTransparency = 1,
	Parent = gui,
})
create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tracker })

table.insert(refreshers, function()
	clear(tracker)
	if not state then
		return
	end
	local any = false
	for questId, progress in state.Quests do
		local quest = QuestConfig.Quests[questId]
		if quest then
			if not any then
				label(tracker, "QUESTS", {
					Font = Enum.Font.GothamBlack,
					Color = GOLD,
					XAlign = Enum.TextXAlignment.Right,
					Order = 0,
				})
				any = true
			end
			local line = label(tracker, ("%s  %d/%d"):format(quest.Name, math.min(progress, quest.Amount), quest.Amount), {
				XAlign = Enum.TextXAlignment.Right,
				TextSize = 14,
				Order = 1,
			})
			line.TextStrokeTransparency = 0.5
		end
	end
end)

---------------------------------------------------------------------
-- RAID BANNER
---------------------------------------------------------------------
local raidBanner = label(gui, "", {
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	Color = Color3.fromRGB(255, 80, 110),
	XAlign = Enum.TextXAlignment.Center,
	Position = UDim2.new(0.5, -200, 0, 36),
	Size = UDim2.fromOffset(400, 26),
})
raidBanner.TextStrokeTransparency = 0.3
task.spawn(function()
	while true do
		local startsAt = workspace:GetAttribute("RaidStartsAt")
		if startsAt then
			raidBanner.Text = "RAID BOSS IN " .. formatTime(startsAt - workspace:GetServerTimeNow())
		elseif workspace:GetAttribute("RaidActive") then
			raidBanner.Text = "RAID BOSS ACTIVE!"
		else
			raidBanner.Text = ""
		end
		-- Keep timers in open windows ticking
		if window.Visible and (currentPanel == "Daily" or currentPanel == "Inventory") then
			panels[currentPanel].Refresh()
		end
		task.wait(1)
	end
end)

---------------------------------------------------------------------
-- MUSIC
---------------------------------------------------------------------
local music = create("Sound", { Name = "Music", Looped = false, Parent = SoundService })
local playlistIndex = 0
local function musicVolume()
	return (player:GetAttribute("Setting_MusicVolume") or 0.5) * 0.6
end
local function playNextSong()
	local inMenu = player:GetAttribute("MenuOpen") == true
	local id
	if inMenu and SoundPlayer.ToId(SoundConfig.MenuMusic) then
		id = SoundPlayer.ToId(SoundConfig.MenuMusic)
		music.Looped = true
	elseif #SoundConfig.Music > 0 then
		playlistIndex = playlistIndex % #SoundConfig.Music + 1
		id = SoundPlayer.ToId(SoundConfig.Music[playlistIndex])
		music.Looped = #SoundConfig.Music == 1
	end
	music:Stop()
	if id then
		music.SoundId = id
		music.Volume = musicVolume()
		music:Play()
	end
end
music.Ended:Connect(playNextSong)
player:GetAttributeChangedSignal("Setting_MusicVolume"):Connect(function()
	music.Volume = musicVolume()
end)

---------------------------------------------------------------------
-- VIP CHAT TAG
---------------------------------------------------------------------
pcall(function()
	TextChatService.OnIncomingMessage = function(message)
		local properties = Instance.new("TextChatMessageProperties")
		local source = message.TextSource
		local sender = source and Players:GetPlayerByUserId(source.UserId)
		if sender and sender:GetAttribute("VIP") then
			properties.PrefixText = '<font color="#FFD75A">[VIP]</font> ' .. message.PrefixText
		end
		return properties
	end
end)

---------------------------------------------------------------------
-- SERVER MESSAGES
---------------------------------------------------------------------
pushRemote.OnClientEvent:Connect(function(kind, payload)
	if kind == "State" then
		setState(payload)
	elseif kind == "TradeInvite" then
		inviteFrom = payload.FromId
		inviteText.Text = payload.From .. " wants to trade with you"
		invitePopup.Visible = true
		task.delay(30, function()
			if inviteFrom == payload.FromId then
				invitePopup.Visible = false
			end
		end)
	elseif kind == "TradeState" then
		tradeState = payload
		if not (window.Visible and currentPanel == "Trade") then
			openPanel("Trade")
		else
			tradePanel.Refresh()
		end
	elseif kind == "TradeClosed" then
		tradeState = nil
		if window.Visible and currentPanel == "Trade" then
			tradePanel.Refresh()
			status.Text = payload and payload.Message or "Trade closed"
			status.TextColor3 = GRAY
		end
	end
end)

---------------------------------------------------------------------
-- NPC PROMPTS
---------------------------------------------------------------------
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local which = prompt:GetAttribute("OpenPanel")
	if which == "Shop" then
		openPanel("Shop", "npc")
	elseif which == "Quests" then
		openPanel("Quests", prompt:GetAttribute("NPC"))
	end
end)

---------------------------------------------------------------------
-- SHOW / HIDE WITH THE MENU
---------------------------------------------------------------------
local function refreshVisibility()
	local inMenu = player:GetAttribute("MenuOpen") == true
	gui.Enabled = not inMenu
	if inMenu then
		window.Visible = false
	end
	playNextSong()
end
player:GetAttributeChangedSignal("MenuOpen"):Connect(refreshVisibility)
for _, attribute in { "Level", "Yen", "Pass_VIP", "Pass_DoubleXP", "Pass_DoubleYen" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if window.Visible and currentPanel then
			panels[currentPanel].Refresh()
		end
	end)
end

-- First load
applySettings()
refreshVisibility()
task.spawn(function()
	setState(request("GetState"))
	if status then
		status.Text = ""
	end
	-- Nudge them toward the daily reward
	if state and state.Daily and state.Daily.CanClaim then
		local b = dailyPanel.Button
		TweenService:Create(b, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 6, true), {
			BackgroundColor3 = Color3.fromRGB(120, 90, 20),
		}):Play()
	end
end)
